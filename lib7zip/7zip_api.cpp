// 7zip_api.cpp — C API wrapping 7zip's C++ internals
// See 7zip_api.h for the public interface.

#include "7zip_api.h"

#include "../CPP/Common/MyWindows.h"
#include "../CPP/Common/MyString.h"
#include "../CPP/Common/MyCom.h"
#include "../CPP/Common/StringConvert.h"
#include "../CPP/Common/Wildcard.h"

#include "../CPP/Windows/FileDir.h"
#include "../CPP/Windows/FileName.h"
#include "../CPP/Windows/PropVariant.h"

#include "../CPP/7zip/Archive/IArchive.h"
#include "../CPP/7zip/UI/Common/OpenArchive.h"
#include "../CPP/7zip/UI/Common/LoadCodecs.h"
#include "../CPP/7zip/UI/Common/Extract.h"
#include "../CPP/7zip/UI/Common/Update.h"
#include "../CPP/7zip/UI/Common/UpdateCallback.h"
#include "../CPP/7zip/UI/Common/ArchiveOpenCallback.h"
#include "../CPP/7zip/UI/Common/EnumDirItems.h"
#include "../CPP/7zip/UI/Common/Property.h"
#include "../CPP/7zip/Common/FileStreams.h"
#include "../CPP/7zip/IProgress.h"
#include "../CPP/Common/IntToString.h"

#include <cstring>

// ---- Global codec registry (initialised once) ----
static CCodecs* g_codecs = nullptr;
static CObjectVector<COpenType> g_emptyTypes;
static CIntVector g_emptyExcludedFormats;

static void ensure_codecs() {
    if (g_codecs) return;
    g_codecs = new CCodecs;
    // Z7_STATIC_LINK: formats registered via static initializers
    g_codecs->Load();
}

// ---- Private handle ----
struct sz_archive_impl {
    CArchiveLink link;
    UString      arcPath;
};

// ---- Helpers ----
static UString utf8_to_ustring(const char* s) {
    return MultiByteToUnicodeString(s, CP_UTF8);
}

static void ustring_to_utf8(const UString& u, char* buf, size_t buflen) {
    AString a = UnicodeStringToMultiByte(u, CP_UTF8);
    strncpy(buf, a.Ptr(), buflen - 1);
    buf[buflen - 1] = '\0';
}

// ---- Zip-Slip prevention: strip ".." and absolute-path components ----
// An archive entry whose stored path is "../../evil" could escape _destDir.
// This function splits the raw path and rebuilds it, silently dropping any
// component that is "..", ".", or empty, and never prepending a separator
// (so absolute paths become relative automatically).
static FString SanitizeArchivePath(const FString& raw) {
    FString safe;
    FString component;
    const unsigned len = raw.Len();
    for (unsigned i = 0; i <= len; i++) {
        const FChar c = (i < len) ? raw[i] : FCHAR_PATH_SEPARATOR;
        const bool isSep = (i == len)
            || c == FCHAR_PATH_SEPARATOR
            || c == (FChar)'/'
            || c == (FChar)'\\';
        if (isSep) {
            if (!component.IsEmpty()
                    && component != FTEXT("..")
                    && component != FTEXT(".")) {
                if (!safe.IsEmpty()) safe += FCHAR_PATH_SEPARATOR;
                safe += component;
            }
            component.Empty();
        } else {
            component += raw[i];
        }
    }
    return safe;
}

// ---- Direct IArchiveExtractCallback implementation (bypasses CArchiveExtractCallback) ----
// Avoids the null-pointer crash when passing nullptr for IFolderArchiveExtractCallback.
class CSimpleExtractCallback
    : public IArchiveExtractCallback
    , public ICryptoGetTextPassword
    , public CMyUnknownImp {
    IInArchive* _archive;
    FString     _destDir;
    UString     _password;
    bool        _passwordDefined = false;
    CMyComPtr<ISequentialOutStream> _outStream;

public:
    CSimpleExtractCallback(IInArchive* arc, const FString& destDir)
        : _archive(arc), _destDir(destDir) {}

    Z7_COM_QI_BEGIN2(IArchiveExtractCallback)
        Z7_COM_QI_ENTRY(IProgress)
        Z7_COM_QI_ENTRY(ICryptoGetTextPassword)
    Z7_COM_QI_END
    Z7_COM_ADDREF_RELEASE

    // IProgress
    Z7_COM7F_IMF(SetTotal(UInt64)) Z7_override { return S_OK; }
    Z7_COM7F_IMF(SetCompleted(const UInt64 *)) Z7_override { return S_OK; }

    // IArchiveExtractCallback
    Z7_COM7F_IMF(GetStream(UInt32 index, ISequentialOutStream **outStream, Int32 askExtractMode)) Z7_override {
        *outStream = nullptr;
        _outStream.Release();
        if (askExtractMode != NArchive::NExtract::NAskMode::kExtract) return S_OK;

        NWindows::NCOM::CPropVariant prop;

        // Check if directory entry
        bool isDir = false;
        if (_archive->GetProperty(index, kpidIsDir, &prop) == S_OK && prop.vt == VT_BOOL)
            isDir = (prop.boolVal != VARIANT_FALSE);

        // Get the path within the archive and sanitize against Zip-Slip traversal.
        prop.Clear();
        FString itemPath;
        if (_archive->GetProperty(index, kpidPath, &prop) == S_OK && prop.vt == VT_BSTR) {
            itemPath = SanitizeArchivePath(us2fs(UString(prop.bstrVal)));
        }
        if (itemPath.IsEmpty()) itemPath = FTEXT("extracted_file");

        FString fullPath = _destDir + itemPath;

        if (isDir) {
            NWindows::NFile::NDir::CreateComplexDir(fullPath);
            return S_OK;
        }

        // Create parent directory
        FString dirPart;
        NWindows::NFile::NDir::GetOnlyDirPrefix(fullPath, dirPart);
        if (!dirPart.IsEmpty())
            NWindows::NFile::NDir::CreateComplexDir(dirPart);

        COutFileStream* spec = new COutFileStream;
        CMyComPtr<ISequentialOutStream> fileStream(spec);
        if (!spec->Create_NEW(fullPath)) return E_FAIL;

        _outStream = fileStream;
        *outStream = fileStream.Detach();
        return S_OK;
    }
    Z7_COM7F_IMF(PrepareOperation(Int32)) Z7_override { return S_OK; }
    Z7_COM7F_IMF(SetOperationResult(Int32)) Z7_override { _outStream.Release(); return S_OK; }

    // ICryptoGetTextPassword — supplies the password for encrypted entries.
    Z7_COM7F_IMF(CryptoGetTextPassword(BSTR *password)) Z7_override {
        if (password) *password = _passwordDefined ? SysAllocString(_password.Ptr()) : nullptr;
        return _passwordDefined ? S_OK : S_FALSE;
    }

public:
    void SetPassword(const UString& pwd, bool defined) {
        _password = pwd;
        _passwordDefined = defined;
    }
};

// ---- Minimal IOpenCallbackUI stub (pure virtual interface — no COM ref counting) ----
struct CSimpleOpenCallback: public IOpenCallbackUI
{
    virtual HRESULT Open_CheckBreak() Z7_override { return S_OK; }
    virtual HRESULT Open_SetTotal(const UInt64 *, const UInt64 *) Z7_override { return S_OK; }
    virtual HRESULT Open_SetCompleted(const UInt64 *, const UInt64 *) Z7_override { return S_OK; }
    virtual HRESULT Open_Finished() Z7_override { return S_OK; }
#ifndef Z7_NO_CRYPTO
    virtual HRESULT Open_CryptoGetTextPassword(BSTR *) Z7_override { return S_FALSE; }
#endif
};


// ---- Minimal IUpdateCallbackUI2 stub (pure virtual interfaces — no COM ref counting) ----
struct CSimpleUpdateCallback: public IUpdateCallbackUI2
{
    UString Password;
    bool    PasswordDefined = false;

    // IUpdateCallbackUI
    virtual HRESULT WriteSfx(const wchar_t *, UInt64) Z7_override { return S_OK; }
    virtual HRESULT SetTotal(UInt64) Z7_override { return S_OK; }
    virtual HRESULT SetCompleted(const UInt64 *) Z7_override { return S_OK; }
    virtual HRESULT SetRatioInfo(const UInt64 *, const UInt64 *) Z7_override { return S_OK; }
    virtual HRESULT CheckBreak() Z7_override { return S_OK; }
    virtual HRESULT SetNumItems(const CArcToDoStat &) Z7_override { return S_OK; }
    virtual HRESULT GetStream(const wchar_t *, bool, bool, UInt32) Z7_override { return S_OK; }
    virtual HRESULT OpenFileError(const FString &, DWORD) Z7_override { return S_OK; }
    virtual HRESULT ReadingFileError(const FString &, DWORD) Z7_override { return S_OK; }
    virtual HRESULT SetOperationResult(Int32) Z7_override { return S_OK; }
    virtual HRESULT ReportExtractResult(Int32, Int32, const wchar_t *) Z7_override { return S_OK; }
    virtual HRESULT ReportUpdateOperation(UInt32, const wchar_t *, bool) Z7_override { return S_OK; }
    virtual HRESULT CryptoGetTextPassword2(Int32 *defined, BSTR *password) Z7_override {
        if (defined) *defined = PasswordDefined ? 1 : 0;
        if (password) *password = PasswordDefined ? SysAllocString(Password.Ptr()) : nullptr;
        return S_OK;
    }
    virtual HRESULT CryptoGetTextPassword(BSTR *password) Z7_override {
        if (password) *password = PasswordDefined ? SysAllocString(Password.Ptr()) : nullptr;
        return PasswordDefined ? S_OK : S_FALSE;
    }
    virtual HRESULT ShowDeleteFile(const wchar_t *, bool) Z7_override { return S_OK; }

    // IUpdateCallbackUI2
    virtual HRESULT OpenResult(const CCodecs *, const CArchiveLink &, const wchar_t *, HRESULT) Z7_override { return S_OK; }
    virtual HRESULT StartScanning() Z7_override { return S_OK; }
    virtual HRESULT FinishScanning(const CDirItemsStat &) Z7_override { return S_OK; }
    virtual HRESULT StartOpenArchive(const wchar_t *) Z7_override { return S_OK; }
    virtual HRESULT StartArchive(const wchar_t *, bool) Z7_override { return S_OK; }
    virtual HRESULT FinishArchive(const CFinishArchiveStat &) Z7_override { return S_OK; }
    virtual HRESULT DeletingAfterArchiving(const FString &, bool) Z7_override { return S_OK; }
    virtual HRESULT FinishDeletingAfterArchiving() Z7_override { return S_OK; }
    virtual HRESULT MoveArc_Start(const wchar_t *, const wchar_t *, UInt64, Int32) Z7_override { return S_OK; }
    virtual HRESULT MoveArc_Progress(UInt64, UInt64) Z7_override { return S_OK; }
    virtual HRESULT MoveArc_Finish() Z7_override { return S_OK; }

    // IDirItemsCallback
    virtual HRESULT ScanError(const FString &, DWORD) Z7_override { return S_OK; }
    virtual HRESULT ScanProgress(const CDirItemsStat &, const FString &, bool) Z7_override { return S_OK; }
};


// ---- C API implementation ----

extern "C" {

int sz_open(const char* path, sz_archive_t* out) {
    if (!path || !out) return SZ_ERR_PARAM;
    try {
        ensure_codecs();

        sz_archive_impl* impl = new sz_archive_impl();
        impl->arcPath = utf8_to_ustring(path);

        COpenOptions opts;
        opts.codecs = g_codecs;
        opts.types  = &g_emptyTypes;
#ifndef Z7_SFX
        opts.props  = nullptr;
#endif
        opts.excludedFormats = &g_emptyExcludedFormats;
        opts.filePath = impl->arcPath;

        CSimpleOpenCallback openCallback;
        HRESULT hr = impl->link.Open2(opts, &openCallback);
        if (hr != S_OK || impl->link.Arcs.IsEmpty()) {
            delete impl;
            return SZ_ERR_OPEN;
        }

        *out = impl;
        return SZ_OK;
    } catch (...) { return SZ_ERR_IO; }
}

int sz_item_count(sz_archive_t h, uint32_t* out) {
    if (!h || !out) return SZ_ERR_PARAM;
    try {
        IInArchive* arc = h->link.GetArchive();
        if (!arc) return SZ_ERR_OPEN;
        UInt32 n = 0;
        if (arc->GetNumberOfItems(&n) != S_OK) return SZ_ERR_IO;
        *out = (uint32_t)n;
        return SZ_OK;
    } catch (...) { return SZ_ERR_IO; }
}

int sz_item_info(sz_archive_t h, uint32_t index, sz_item_info_t* info) {
    if (!h || !info) return SZ_ERR_PARAM;
    try {
        IInArchive* arc = h->link.GetArchive();
        if (!arc) return SZ_ERR_OPEN;

        UInt32 numItems = 0;
        if (arc->GetNumberOfItems(&numItems) != S_OK) return SZ_ERR_IO;
        if (index >= numItems) return SZ_ERR_PARAM;

        memset(info, 0, sizeof(*info));

        NWindows::NCOM::CPropVariant prop;

        // Path
        if (arc->GetProperty(index, kpidPath, &prop) == S_OK && prop.vt == VT_BSTR)
            ustring_to_utf8(prop.bstrVal, info->path, sizeof(info->path));

        // Size
        prop.Clear();
        if (arc->GetProperty(index, kpidSize, &prop) == S_OK) {
            if (prop.vt == VT_UI8)       info->size = prop.uhVal.QuadPart;
            else if (prop.vt == VT_UI4)  info->size = prop.ulVal;
        }

        // Compressed size
        prop.Clear();
        if (arc->GetProperty(index, kpidPackSize, &prop) == S_OK) {
            if (prop.vt == VT_UI8)       info->compressed = prop.uhVal.QuadPart;
            else if (prop.vt == VT_UI4)  info->compressed = prop.ulVal;
        }

        // CRC
        prop.Clear();
        if (arc->GetProperty(index, kpidCRC, &prop) == S_OK && prop.vt == VT_UI4)
            info->crc = prop.ulVal;

        // IsDir
        prop.Clear();
        if (arc->GetProperty(index, kpidIsDir, &prop) == S_OK && prop.vt == VT_BOOL)
            info->is_dir = (prop.boolVal != VARIANT_FALSE) ? 1 : 0;

        return SZ_OK;
    } catch (...) { return SZ_ERR_IO; }
}

int sz_extract(sz_archive_t h, const char* dest_dir, const char* password,
               sz_progress_fn /*cb*/, void* /*ctx*/) {
    if (!h || !dest_dir) return SZ_ERR_PARAM;
    try {
        IInArchive* arc = h->link.GetArchive();
        if (!arc) return SZ_ERR_OPEN;

        FString dest = us2fs(utf8_to_ustring(dest_dir));
        NWindows::NFile::NDir::CreateComplexDir(dest);

        if (!dest.IsEmpty() && dest.Back() != FCHAR_PATH_SEPARATOR)
            dest += FCHAR_PATH_SEPARATOR;

        CSimpleExtractCallback* spec = new CSimpleExtractCallback(arc, dest);
        const bool hasPassword = password && password[0] != '\0';
        if (hasPassword)
            spec->SetPassword(utf8_to_ustring(password), true);

        CMyComPtr<IArchiveExtractCallback> cb(spec);
        HRESULT hr = arc->Extract(nullptr, (UInt32)(Int32)-1, BoolToInt(false), cb);
        // Wrong password surfaces as E_FAIL/E_INVALIDARG from the codec layer.
        if (hr == E_FAIL || hr == E_INVALIDARG || hr == S_FALSE) return SZ_ERR_PASSWORD;
        return (hr == S_OK) ? SZ_OK : SZ_ERR_IO;
    } catch (...) { return SZ_ERR_IO; }
}

void sz_close(sz_archive_t h) {
    if (h) {
        h->link.Close();
        delete h;
    }
}

int sz_compress(const char** paths, int count, const char* out_path,
                const char* fmt, int level, const char* password,
                sz_progress_fn /*cb*/, void* /*ctx*/) {
    if (!paths || count <= 0 || !out_path) return SZ_ERR_PARAM;
    try {
        ensure_codecs();

        UString arcPath = utf8_to_ustring(out_path);
        const char* fmtStr = fmt ? fmt : "7z";
        UString formatName = utf8_to_ustring(fmtStr);

        int formatIndex = g_codecs->FindOutFormatFromName(formatName);
        if (formatIndex < 0) return SZ_ERR_FORMAT;

        NWildcard::CCensor censor;
        for (int i = 0; i < count; i++) {
            if (!paths[i]) return SZ_ERR_PARAM;
            censor.AddPreItem_NoWildcard(utf8_to_ustring(paths[i]));
        }

        CObjectVector<COpenType> types;
        CUpdateOptions updateOpts;
        updateOpts.MethodMode.Type.FormatIndex = formatIndex;
        updateOpts.MethodMode.Type_Defined = true;
        updateOpts.SetActionCommand_Add();

        // Compression level: set property "x" (same as CLI -mx=N)
        if (level >= 0 && level <= 9) {
            CProperty prop;
            prop.Name = UString(L"x");
            wchar_t buf[4];
            ConvertUInt32ToString((UInt32)level, buf);
            prop.Value = UString(buf);
            updateOpts.MethodMode.Properties.Add(prop);
        }

        // Password — delivered only via callback; CUpdateOptions has no password field
        const bool hasPassword = password && password[0] != '\0';

        CUpdateErrorInfo errorInfo;
        CSimpleUpdateCallback callbackSpec;
        if (hasPassword) {
            callbackSpec.Password = utf8_to_ustring(password);
            callbackSpec.PasswordDefined = true;
        }

        HRESULT hr = UpdateArchive(
            g_codecs,
            types,
            arcPath,
            censor,
            updateOpts,
            errorInfo,
            nullptr,
            &callbackSpec,
            true
        );

        return (hr == S_OK) ? SZ_OK : SZ_ERR_IO;
    } catch (...) { return SZ_ERR_IO; }
}

const char* sz_error_str(int code) {
    switch (code) {
        case SZ_OK:           return "ok";
        case SZ_ERR_OPEN:     return "could not open archive";
        case SZ_ERR_PASSWORD: return "wrong or missing password";
        case SZ_ERR_IO:       return "i/o error";
        case SZ_ERR_FORMAT:   return "unsupported format";
        case SZ_ERR_MEM:      return "out of memory";
        case SZ_ERR_PARAM:    return "invalid parameter";
        default:              return "unknown error";
    }
}

} // extern "C"
