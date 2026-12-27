#ifndef _WIN32_WINNT
#define _WIN32_WINNT 0x0602
#endif
#include <windows.h>
#include <shobjidl.h>
#include <brl.mod/blitz.mod/blitz.h>

// Veto the Shell's permanent-delete path, including for non-recyclable items.
class RecycleGuard final : public IFileOperationProgressSink {
    LONG refs = 1;
public:
    HRESULT result = E_ABORT;
    PWSTR destination = nullptr;
    HRESULT STDMETHODCALLTYPE QueryInterface(REFIID id, void **out) override {
        if (!out) return E_POINTER;
        *out = nullptr;
        if (id != IID_IUnknown && id != IID_IFileOperationProgressSink) return E_NOINTERFACE;
        *out = static_cast<IFileOperationProgressSink *>(this);
        AddRef();
        return S_OK;
    }
    ULONG STDMETHODCALLTYPE AddRef() override { return InterlockedIncrement(&refs); }
    ULONG STDMETHODCALLTYPE Release() override {
        ULONG count = InterlockedDecrement(&refs);
        if (!count) delete this;
        return count;
    }
    HRESULT STDMETHODCALLTYPE PreDeleteItem(DWORD flags, IShellItem *) override {
        return flags & TSF_DELETE_RECYCLE_IF_POSSIBLE ? S_OK : E_ABORT;
    }
    HRESULT STDMETHODCALLTYPE PostDeleteItem(DWORD, IShellItem *, HRESULT hr, IShellItem *recycled) override {
        result = FAILED(hr) ? hr : (recycled ? S_OK : E_ABORT);
        if (SUCCEEDED(result) && !destination)
            recycled->GetDisplayName(SIGDN_FILESYSPATH, &destination);
        return S_OK;
    }
    HRESULT STDMETHODCALLTYPE StartOperations() override { return S_OK; }
    HRESULT STDMETHODCALLTYPE FinishOperations(HRESULT) override { return S_OK; }
    HRESULT STDMETHODCALLTYPE PreRenameItem(DWORD, IShellItem *, LPCWSTR) override { return S_OK; }
    HRESULT STDMETHODCALLTYPE PostRenameItem(DWORD, IShellItem *, LPCWSTR, HRESULT, IShellItem *) override { return S_OK; }
    HRESULT STDMETHODCALLTYPE PreMoveItem(DWORD, IShellItem *, IShellItem *, LPCWSTR) override { return S_OK; }
    HRESULT STDMETHODCALLTYPE PostMoveItem(DWORD, IShellItem *, IShellItem *, LPCWSTR, HRESULT, IShellItem *) override { return S_OK; }
    HRESULT STDMETHODCALLTYPE PreCopyItem(DWORD, IShellItem *, IShellItem *, LPCWSTR) override { return S_OK; }
    HRESULT STDMETHODCALLTYPE PostCopyItem(DWORD, IShellItem *, IShellItem *, LPCWSTR, HRESULT, IShellItem *) override { return S_OK; }
    HRESULT STDMETHODCALLTYPE PreNewItem(DWORD, IShellItem *, LPCWSTR) override { return S_OK; }
    HRESULT STDMETHODCALLTYPE PostNewItem(DWORD, IShellItem *, LPCWSTR, LPCWSTR, DWORD, HRESULT, IShellItem *) override { return S_OK; }
    HRESULT STDMETHODCALLTYPE UpdateProgress(UINT, UINT) override { return S_OK; }
    HRESULT STDMETHODCALLTYPE ResetTimer() override { return S_OK; }
    HRESULT STDMETHODCALLTYPE PauseTimer() override { return S_OK; }
    HRESULT STDMETHODCALLTYPE ResumeTimer() override { return S_OK; }
};

extern "C" int io_trash_windows(const wchar_t *path, BBString **destination) {
    HRESULT hr = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    if (FAILED(hr)) return hr;
    IShellItem *source = nullptr;
    IFileOperation *operation = nullptr;
    auto sink = new RecycleGuard();
    hr = SHCreateItemFromParsingName(path, nullptr, IID_PPV_ARGS(&source));
    if (SUCCEEDED(hr)) hr = CoCreateInstance(CLSID_FileOperation, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&operation));
    if (SUCCEEDED(hr)) hr = operation->SetOperationFlags(FOF_NO_UI | FOFX_EARLYFAILURE |
                                                        FOFX_RECYCLEONDELETE | FOFX_ADDUNDORECORD);
    if (SUCCEEDED(hr)) hr = operation->DeleteItem(source, sink);
    if (SUCCEEDED(hr)) hr = operation->PerformOperations();
    BOOL aborted = TRUE;
    if (SUCCEEDED(hr)) hr = operation->GetAnyOperationsAborted(&aborted);
    if (SUCCEEDED(hr)) hr = aborted ? E_ABORT : sink->result;
    if (operation) operation->Release();
    if (source) source->Release();
    if (sink->destination) {
        if (SUCCEEDED(hr)) *destination = bbStringFromWString((BBChar *)sink->destination);
        CoTaskMemFree(sink->destination);
    }
    sink->Release();
    CoUninitialize();
    return hr;
}
