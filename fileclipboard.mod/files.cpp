#include <windows.h>
#include <shlobj.h>
#include <string>
#include <vector>
#include <brl.mod/blitz.mod/blitz.h>

static UINT effectFormat() { return RegisterClipboardFormatW(L"Preferred DropEffect"); }
static std::wstring pathAt(BBArray *items,int i) {
    BBString *s = ((BBString **)BBARRAYDATA(items,items->dims))[i];
    std::wstring path((wchar_t *)s->buf,s->length);
    for (auto &c : path) if (c==L'/') c=L'\\';
    return path;
}
extern "C" BBArray *io_file_read(BBString *, int *cut, BBInt64 *revision) {
    if (!OpenClipboard(nullptr)) return &bbEmptyArray;
    HDROP drop = (HDROP)GetClipboardData(CF_HDROP);
    UINT count = drop ? DragQueryFileW(drop,0xffffffff,nullptr,0) : 0;
    BBArray *result = &bbEmptyArray;
    if (count && count<=65536) {
        result = bbArrayNew1D("$",count);
        BBString **paths = (BBString **)BBARRAYDATA(result,result->dims);
        for (UINT i=0;i<count;i++) {
            UINT n = DragQueryFileW(drop,i,nullptr,0);
            if (!n || n>32767) { result=&bbEmptyArray; break; }
            std::vector<wchar_t> path(n+1);
            if (DragQueryFileW(drop,i,path.data(),n+1)!=n) { result=&bbEmptyArray; break; }
            paths[i] = bbStringFromWString((BBChar *)path.data());
        }
        HANDLE effect = GetClipboardData(effectFormat());
        if (effect && GlobalSize(effect)>=sizeof(DWORD)) {
            DWORD *value = (DWORD *)GlobalLock(effect);
            if (value) {
                *cut = *value==DROPEFFECT_MOVE;
                GlobalUnlock(effect);
            }
        }
    }
    *revision = GetClipboardSequenceNumber();
    CloseClipboard();
    return result;
}

static bool publish(UINT format,const void *data,size_t size) {
    HGLOBAL block = GlobalAlloc(GMEM_MOVEABLE,size);
    if (!block) return false;
    void *ptr = GlobalLock(block);
    if (ptr) {
        memcpy(ptr,data,size);
        GlobalUnlock(block);
        if (SetClipboardData(format,block)) return true;
    }
    GlobalFree(block);
    return false;
}

extern "C" int io_file_write(BBString *,BBArray *paths,int cut,BBInt64 expected) {
    std::vector<BYTE> bytes(sizeof(DROPFILES),0);
    for (int i=0;i<paths->scales[0];i++) {
        auto path=pathAt(paths,i);
        auto p=(const BYTE *)path.c_str();
        bytes.insert(bytes.end(),p,p+sizeof(wchar_t)*(path.size()+1));
    }
    bytes.resize(bytes.size()+sizeof(wchar_t));
    DROPFILES *header=(DROPFILES *)bytes.data();
    header->pFiles=sizeof(DROPFILES);
    header->fWide=TRUE;
    HWND owner=GetActiveWindow();
    if (!owner) owner=GetConsoleWindow();
    if (!owner || !OpenClipboard(owner)) return 0;
    // A zero sequence number cannot establish that this is still the same cut.
    bool ok=(expected<0 || (expected>0 && expected==GetClipboardSequenceNumber())) && EmptyClipboard();
    if (ok && paths->scales[0]) {
        DWORD effect=cut ? DROPEFFECT_MOVE : DROPEFFECT_COPY;
        ok=publish(CF_HDROP,bytes.data(),bytes.size()) && publish(effectFormat(),&effect,sizeof(effect));
    }
    CloseClipboard();
    return ok;
}

class FileSource final : public IDropSource {
    LONG refs=1;
public:
    HRESULT STDMETHODCALLTYPE QueryInterface(REFIID iid,void **out) override {
        if (!out) return E_POINTER;
        *out=nullptr;
        if (iid!=IID_IUnknown && iid!=IID_IDropSource) return E_NOINTERFACE;
        *out=static_cast<IDropSource *>(this);
        AddRef();
        return S_OK;
    }
    ULONG STDMETHODCALLTYPE AddRef() override { return InterlockedIncrement(&refs); }
    ULONG STDMETHODCALLTYPE Release() override {
        ULONG count=InterlockedDecrement(&refs);
        if (!count) delete this;
        return count;
    }
    HRESULT STDMETHODCALLTYPE QueryContinueDrag(BOOL escape,DWORD state) override {
        if (escape) return DRAGDROP_S_CANCEL;
        return state & MK_LBUTTON ? S_OK : DRAGDROP_S_DROP;
    }
    HRESULT STDMETHODCALLTYPE GiveFeedback(DWORD) override { return DRAGDROP_S_USEDEFAULTCURSORS; }
};

extern "C" int io_file_drag(BBArray *paths) {
    if (!(GetAsyncKeyState(VK_LBUTTON)&0x8000) || FAILED(OleInitialize(nullptr))) return 0;
    IShellItemArray *array=nullptr;
    IDataObject *data=nullptr;
    std::vector<PIDLIST_ABSOLUTE> ids(paths->scales[0],nullptr);
    HRESULT hr=S_OK;
    for (size_t i=0;i<ids.size() && SUCCEEDED(hr);i++)
        hr=SHParseDisplayName(pathAt(paths,i).c_str(),nullptr,&ids[i],0,nullptr);
    if (SUCCEEDED(hr)) hr=SHCreateShellItemArrayFromIDLists(ids.size(),(PCIDLIST_ABSOLUTE *)ids.data(),&array);
    if (SUCCEEDED(hr)) hr=array->BindToHandler(nullptr,BHID_DataObject,IID_PPV_ARGS(&data));
    if (SUCCEEDED(hr)) {
        FileSource *source=new FileSource();
        DWORD effect=0;
        hr=DoDragDrop(data,source,DROPEFFECT_COPY,&effect);
        source->Release();
    }
    if (data) data->Release();
    if (array) array->Release();
    for (auto id:ids) CoTaskMemFree(id);
    OleUninitialize();
    return SUCCEEDED(hr);
}
