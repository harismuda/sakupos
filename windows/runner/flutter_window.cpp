#include "flutter_window.h"

#include <flutter/standard_method_codec.h>
#include <windows.h>
#include <winspool.h>

#include <cstdint>
#include <optional>
#include <string>
#include <vector>

#include "flutter/generated_plugin_registrant.h"

namespace {

std::string WideToUtf8(const wchar_t* wide) {
  if (!wide || !*wide) return "";
  int len = WideCharToMultiByte(CP_UTF8, 0, wide, -1, nullptr, 0, nullptr,
                                nullptr);
  if (len <= 1) return "";
  std::string out(static_cast<size_t>(len - 1), '\0');
  WideCharToMultiByte(CP_UTF8, 0, wide, -1, out.data(), len, nullptr, nullptr);
  return out;
}

std::wstring Utf8ToWide(const std::string& utf8) {
  if (utf8.empty()) return L"";
  int len = MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(), -1, nullptr, 0);
  if (len <= 1) return L"";
  std::wstring out(static_cast<size_t>(len - 1), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(), -1, out.data(), len);
  return out;
}

flutter::EncodableList EnumerateWindowsPrinters() {
  flutter::EncodableList list;
  DWORD needed = 0;
  DWORD returned = 0;
  const DWORD flags = PRINTER_ENUM_LOCAL | PRINTER_ENUM_CONNECTIONS;
  EnumPrintersW(flags, nullptr, 2, nullptr, 0, &needed, &returned);
  if (needed == 0) return list;

  std::vector<BYTE> buffer(needed);
  if (!EnumPrintersW(flags, nullptr, 2, buffer.data(), needed, &needed,
                     &returned)) {
    return list;
  }

  const auto* infos = reinterpret_cast<const PRINTER_INFO_2W*>(buffer.data());
  for (DWORD i = 0; i < returned; ++i) {
    if (!infos[i].pPrinterName) continue;
    const std::string name = WideToUtf8(infos[i].pPrinterName);
    if (name.empty()) continue;
    flutter::EncodableMap entry;
    entry[flutter::EncodableValue("name")] = flutter::EncodableValue(name);
    entry[flutter::EncodableValue("address")] = flutter::EncodableValue(name);
    list.push_back(flutter::EncodableValue(entry));
  }
  return list;
}

bool SendRawBytesToWindowsPrinter(const std::string& printer_name,
                                  const std::vector<uint8_t>& bytes,
                                  std::string* error_out) {
  std::wstring wide_name = Utf8ToWide(printer_name);
  HANDLE printer_handle = nullptr;
  if (!OpenPrinterW(wide_name.data(), &printer_handle, nullptr) ||
      !printer_handle) {
    if (error_out) {
      *error_out =
          "Printer \"" + printer_name + "\" tidak ditemukan di Windows.";
    }
    return false;
  }

  wchar_t doc_name[] = L"SakuPOS Receipt";
  wchar_t data_type[] = L"RAW";
  DOC_INFO_1W doc_info{};
  doc_info.pDocName = doc_name;
  doc_info.pOutputFile = nullptr;
  doc_info.pDatatype = data_type;

  bool ok = false;
  if (StartDocPrinterW(printer_handle, 1,
                       reinterpret_cast<LPBYTE>(&doc_info)) != 0) {
    if (StartPagePrinter(printer_handle)) {
      DWORD written = 0;
      if (WritePrinter(printer_handle,
                       const_cast<uint8_t*>(bytes.data()),
                       static_cast<DWORD>(bytes.size()), &written) &&
          written == bytes.size()) {
        ok = true;
      } else if (error_out) {
        *error_out = "Gagal mengirim data ESC/POS ke spooler Windows.";
      }
      EndPagePrinter(printer_handle);
    } else if (error_out) {
      *error_out = "Gagal memulai halaman cetak pada printer Windows.";
    }
    EndDocPrinter(printer_handle);
  } else if (error_out) {
    *error_out = "Gagal memulai dokumen RAW pada printer Windows.";
  }

  ClosePrinter(printer_handle);
  return ok;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetupThermalPrinterChannel();
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::SetupThermalPrinterChannel() {
  printer_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "com.seporsi.seporsi_mini_pos/printer",
          &flutter::StandardMethodCodec::GetInstance());

  printer_channel_->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
             result) {
        if (call.method_name() == "getBondedDevices") {
          result->Success(flutter::EncodableValue(EnumerateWindowsPrinters()));
          return;
        }
        if (call.method_name() == "printBytes") {
          const auto* args =
              std::get_if<flutter::EncodableMap>(call.arguments());
          if (!args) {
            result->Error("INVALID_ARGS", "Argumen cetak tidak valid.");
            return;
          }
          auto addr_it = args->find(flutter::EncodableValue("address"));
          auto bytes_it = args->find(flutter::EncodableValue("bytes"));
          if (addr_it == args->end() || bytes_it == args->end()) {
            result->Error("INVALID_ARGS",
                          "Nama printer atau data struk kosong.");
            return;
          }
          const auto* printer_name = std::get_if<std::string>(&addr_it->second);
          const auto* bytes =
              std::get_if<std::vector<uint8_t>>(&bytes_it->second);
          if (!printer_name || printer_name->empty() || !bytes ||
              bytes->empty()) {
            result->Error("INVALID_ARGS",
                          "Nama printer atau data struk tidak valid.");
            return;
          }
          std::string error_msg;
          if (SendRawBytesToWindowsPrinter(*printer_name, *bytes, &error_msg)) {
            result->Success(flutter::EncodableValue("ok"));
          } else {
            result->Error("PRINT_ERROR", error_msg);
          }
          return;
        }
        result->NotImplemented();
      });
}

void FlutterWindow::OnDestroy() {
  printer_channel_.reset();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
