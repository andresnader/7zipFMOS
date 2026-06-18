// GuidDefs.cpp — defines all IID_I* constants for lib7zip_static.a
// Must be compiled with INITGUID defined so that Z7_DEFINE_GUID emits
// actual storage (not just extern declarations).

#include "../CPP/Common/MyInitGuid.h"

// Pull in every interface header so their IIDs get defined here.
#include "../CPP/7zip/IDecl.h"
#include "../CPP/7zip/IProgress.h"
#include "../CPP/7zip/IStream.h"
#include "../CPP/7zip/ICoder.h"
#include "../CPP/7zip/IPassword.h"
#include "../CPP/7zip/Archive/IArchive.h"
#include "../CPP/7zip/UI/Common/IFileExtractCallback.h"

// On non-Windows (macOS/Linux), GetModuleDirPrefix is not defined in DLL.cpp
// because it's inside #ifdef _WIN32. Provide a stub here.
#ifndef _WIN32
#include "../CPP/Windows/FileName.h"
namespace NWindows {
namespace NDLL {
FString GetModuleDirPrefix() {
    return FString("." STRING_PATH_SEPARATOR);
}
}} // namespace NWindows::NDLL
#endif
