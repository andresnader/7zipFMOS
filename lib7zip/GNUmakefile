# Builds lib7zip_static.a for macOS arm64.
# Run from repo root: make -C lib7zip -f GNUmakefile
# Compatible with GNU Make 3.81 (macOS system make)

PLATFORM   = arm64
O          = b/m_$(PLATFORM)
LIB_OUT    = $(O)/lib7zip_static.a

CC         = clang
CXX        = clang++
AR         = ar
MY_ARCH    = -arch arm64
DEPLOYMENT_TARGET ?= 13.0
MIN_VERSION_FLAGS = -mmacosx-version-min=$(DEPLOYMENT_TARGET)

# Source root (one level up from lib7zip/)
SRC        = ..

# Base compiler flags
CFLAGS_BASE = $(MY_ARCH) $(MIN_VERSION_FLAGS) -O2 \
  -fvisibility=hidden \
  -D_FILE_OFFSET_BITS=64 \
  -DZ7_STATIC_LINK \
  -I$(SRC)/CPP \
  -I$(SRC)/C

CFLAGS   = $(CFLAGS_BASE)
CXXFLAGS = $(CFLAGS_BASE) -std=c++17

# VPATH: tells make where to search for source files
# Order matters: more specific paths first to avoid collisions
vpath %.c \
  $(SRC)/C

vpath %.cpp \
  . \
  $(SRC)/CPP/Common \
  $(SRC)/CPP/Windows \
  $(SRC)/CPP/7zip/Common \
  $(SRC)/CPP/7zip/UI/Common \
  $(SRC)/CPP/7zip/Archive \
  $(SRC)/CPP/7zip/Archive/Common \
  $(SRC)/CPP/7zip/Archive/7z \
  $(SRC)/CPP/7zip/Archive/Zip \
  $(SRC)/CPP/7zip/Archive/Tar \
  $(SRC)/CPP/7zip/Archive/Rar \
  $(SRC)/CPP/7zip/Compress \
  $(SRC)/CPP/7zip/Crypto

vpath %.S \
  $(SRC)/Asm/arm64

# Single pattern rules using VPATH (GNU Make 3.81 compatible)
$(O)/%.o: %.c
	@mkdir -p $(O)
	$(CC) $(CFLAGS) -c -o $@ $<

$(O)/%.o: %.cpp
	@mkdir -p $(O)
	$(CXX) $(CXXFLAGS) -c -o $@ $<

# arm64 ASM (LzmaDec optimised path)
$(O)/%.o: %.S
	@mkdir -p $(O)
	$(CC) $(MY_ARCH) $(MIN_VERSION_FLAGS) -c -o $@ $<

# -------------------------------------------------------
# C objects (7zip C core)
C_OBJS = \
  $(O)/7zAlloc.o \
  $(O)/7zBuf.o \
  $(O)/7zBuf2.o \
  $(O)/7zCrc.o \
  $(O)/7zCrcOpt.o \
  $(O)/7zDec.o \
  $(O)/7zFile.o \
  $(O)/7zStream.o \
  $(O)/Aes.o \
  $(O)/AesOpt.o \
  $(O)/Alloc.o \
  $(O)/Bra.o \
  $(O)/Bra86.o \
  $(O)/BraIA64.o \
  $(O)/CpuArch.o \
  $(O)/Delta.o \
  $(O)/LzFind.o \
  $(O)/LzFindMt.o \
  $(O)/LzFindOpt.o \
  $(O)/LzmaDec.o \
  $(O)/LzmaEnc.o \
  $(O)/LzmaLib.o \
  $(O)/Ppmd7.o \
  $(O)/Ppmd7Dec.o \
  $(O)/Ppmd7Enc.o \
  $(O)/Ppmd8.o \
  $(O)/Ppmd8Dec.o \
  $(O)/Ppmd8Enc.o \
  $(O)/Sha256.o \
  $(O)/Sha256Opt.o \
  $(O)/Sha512.o \
  $(O)/Sha512Opt.o \
  $(O)/Threads.o \
  $(O)/XzCrc64.o \
  $(O)/XzCrc64Opt.o \
  $(O)/XzDec.o \
  $(O)/XzEnc.o \
  $(O)/XzIn.o \
  $(O)/Bcj2.o \
  $(O)/Bcj2Enc.o \
  $(O)/Blake2s.o \
  $(O)/BwtSort.o \
  $(O)/HuffEnc.o \
  $(O)/Lzma2Dec.o \
  $(O)/Lzma2DecMt.o \
  $(O)/Lzma2Enc.o \
  $(O)/Md5.o \
  $(O)/MtCoder.o \
  $(O)/MtDec.o \
  $(O)/Sha1.o \
  $(O)/Sha1Opt.o \
  $(O)/Sha3.o \
  $(O)/Sort.o \
  $(O)/SwapBytes.o \
  $(O)/Xz.o \
  $(O)/Xxh64.o \
  $(O)/7zArcIn.o \
  $(O)/Ppmd7aDec.o \
  $(O)/ZstdDec.o

# CPP Common objects
# Note: MyWindows.cpp lives in CPP/Common/ (not CPP/Windows/)
COMMON_OBJS = \
  $(O)/CRC.o \
  $(O)/CrcReg.o \
  $(O)/DynLimBuf.o \
  $(O)/IntToString.o \
  $(O)/LzFindPrepare.o \
  $(O)/Md5Reg.o \
  $(O)/MyMap.o \
  $(O)/MyString.o \
  $(O)/MyVector.o \
  $(O)/MyWindows.o \
  $(O)/MyXml.o \
  $(O)/NewHandler.o \
  $(O)/Sha1Prepare.o \
  $(O)/Sha1Reg.o \
  $(O)/Sha256Prepare.o \
  $(O)/Sha256Reg.o \
  $(O)/Sha3Reg.o \
  $(O)/Sha512Prepare.o \
  $(O)/Sha512Reg.o \
  $(O)/StringConvert.o \
  $(O)/StringToInt.o \
  $(O)/UTFConvert.o \
  $(O)/Wildcard.o \
  $(O)/Xxh64Reg.o \
  $(O)/XzCrc64Init.o \
  $(O)/XzCrc64Reg.o

# Windows shim (macOS port)
WIN_OBJS = \
  $(O)/FileDir.o \
  $(O)/FileFind.o \
  $(O)/FileIO.o \
  $(O)/FileName.o \
  $(O)/PropVariant.o \
  $(O)/PropVariantConv.o \
  $(O)/PropVariantUtils.o \
  $(O)/Synchronization.o \
  $(O)/System.o \
  $(O)/TimeUtils.o

# 7zip common (engine layer)
ZIP_COMMON_OBJS = \
  $(O)/CreateCoder.o \
  $(O)/CWrappers.o \
  $(O)/FilePathAutoRename.o \
  $(O)/FileStreams.o \
  $(O)/FilterCoder.o \
  $(O)/InBuffer.o \
  $(O)/InOutTempBuffer.o \
  $(O)/LimitedStreams.o \
  $(O)/LockedStream.o \
  $(O)/MemBlocks.o \
  $(O)/MethodId.o \
  $(O)/MethodProps.o \
  $(O)/MultiOutStream.o \
  $(O)/OffsetStream.o \
  $(O)/OutBuffer.o \
  $(O)/OutMemStream.o \
  $(O)/ProgressMt.o \
  $(O)/ProgressUtils.o \
  $(O)/PropId.o \
  $(O)/StreamBinder.o \
  $(O)/StreamObjects.o \
  $(O)/StreamUtils.o \
  $(O)/UniqBlocks.o \
  $(O)/VirtThread.o

# UI common (open/extract/compress logic)
UI_COMMON_OBJS = \
  $(O)/ArchiveExtractCallback.o \
  $(O)/ArchiveOpenCallback.o \
  $(O)/DefaultName.o \
  $(O)/EnumDirItems.o \
  $(O)/Extract.o \
  $(O)/ExtractingFilePath.o \
  $(O)/LoadCodecs.o \
  $(O)/OpenArchive.o \
  $(O)/PropIDUtils.o \
  $(O)/SetProperties.o \
  $(O)/SortUtils.o \
  $(O)/TempFiles.o \
  $(O)/Update.o \
  $(O)/UpdateAction.o \
  $(O)/UpdateCallback.o \
  $(O)/UpdatePair.o \
  $(O)/UpdateProduce.o

# Compressors
COMPRESS_OBJS = \
  $(O)/Bcj2Coder.o \
  $(O)/Bcj2Register.o \
  $(O)/BcjCoder.o \
  $(O)/BcjRegister.o \
  $(O)/BranchMisc.o \
  $(O)/BranchRegister.o \
  $(O)/ByteSwap.o \
  $(O)/BZip2Crc.o \
  $(O)/BZip2Decoder.o \
  $(O)/BZip2Encoder.o \
  $(O)/BZip2Register.o \
  $(O)/CopyCoder.o \
  $(O)/CopyRegister.o \
  $(O)/DeltaFilter.o \
  $(O)/DeflateDecoder.o \
  $(O)/DeflateEncoder.o \
  $(O)/DeflateRegister.o \
  $(O)/Lzma2Decoder.o \
  $(O)/Lzma2Encoder.o \
  $(O)/Lzma2Register.o \
  $(O)/LzmaDecoder.o \
  $(O)/LzmaEncoder.o \
  $(O)/LzmaRegister.o \
  $(O)/LzOutWindow.o \
  $(O)/PpmdDecoder.o \
  $(O)/PpmdEncoder.o \
  $(O)/PpmdRegister.o \
  $(O)/Rar1Decoder.o \
  $(O)/Rar2Decoder.o \
  $(O)/Rar3Decoder.o \
  $(O)/Rar3Vm.o \
  $(O)/Rar5Decoder.o \
  $(O)/RarCodecsRegister.o \
  $(O)/ImplodeDecoder.o \
  $(O)/ImplodeHuffmanDecoder.o \
  $(O)/LzfseDecoder.o \
  $(O)/PpmdZip.o \
  $(O)/ShrinkDecoder.o \
  $(O)/XzDecoder.o \
  $(O)/XzEncoder.o \
  $(O)/ZDecoder.o \
  $(O)/ZlibDecoder.o \
  $(O)/ZlibEncoder.o \
  $(O)/ZstdDecoder.o

# Crypto
CRYPTO_OBJS = \
  $(O)/7zAes.o \
  $(O)/7zAesRegister.o \
  $(O)/HmacSha1.o \
  $(O)/HmacSha256.o \
  $(O)/MyAes.o \
  $(O)/MyAesReg.o \
  $(O)/Pbkdf2HmacSha1.o \
  $(O)/RandGen.o \
  $(O)/Rar20Crypto.o \
  $(O)/Rar5Aes.o \
  $(O)/RarAes.o \
  $(O)/WzAes.o \
  $(O)/ZipCrypto.o \
  $(O)/ZipStrong.o

# Archive common helpers (FindSignature, DummyOutStream, OutStreamWithCRC, etc.)
ARC_COMMON_OBJS = \
  $(O)/CoderMixer2.o \
  $(O)/DummyOutStream.o \
  $(O)/FindSignature.o \
  $(O)/HandlerOut.o \
  $(O)/InStreamWithCRC.o \
  $(O)/ItemNameUtils.o \
  $(O)/MultiStream.o \
  $(O)/OutStreamWithCRC.o \
  $(O)/ParseProperties.o

# 7z archive sub-objects (7z subdirectory)
ARC_7Z_OBJS = \
  $(O)/7zCompressionMode.o \
  $(O)/7zDecode.o \
  $(O)/7zEncode.o \
  $(O)/7zExtract.o \
  $(O)/7zFolderInStream.o \
  $(O)/7zSpecStream.o

# Archive format handlers
# Notes:
#   - GZip handler: GzHandler.cpp (flat in Archive/, no GZip/ subdir)
#   - BZip2 handler: Bz2Handler.cpp (flat in Archive/, no BZip2/ subdir)
#   - XZ handler: XzHandler.cpp (flat in Archive/, no Xz/ subdir)
#   - Rar handler: RarHandler.cpp in Archive/Rar/ subdir
ARC_OBJS = \
  $(O)/7zHandler.o \
  $(O)/7zHandlerOut.o \
  $(O)/7zHeader.o \
  $(O)/7zIn.o \
  $(O)/7zOut.o \
  $(O)/7zProperties.o \
  $(O)/7zRegister.o \
  $(O)/7zUpdate.o \
  $(O)/ZipAddCommon.o \
  $(O)/ZipHandler.o \
  $(O)/ZipHandlerOut.o \
  $(O)/ZipIn.o \
  $(O)/ZipItem.o \
  $(O)/ZipOut.o \
  $(O)/ZipUpdate.o \
  $(O)/ZipRegister.o \
  $(O)/TarHandler.o \
  $(O)/TarHandlerOut.o \
  $(O)/TarHeader.o \
  $(O)/TarIn.o \
  $(O)/TarOut.o \
  $(O)/TarUpdate.o \
  $(O)/TarRegister.o \
  $(O)/GzHandler.o \
  $(O)/Bz2Handler.o \
  $(O)/XzHandler.o \
  $(O)/RarHandler.o \
  $(O)/Rar5Handler.o

# Our C API bridge object (source in lib7zip/ dir, found via vpath ".")
# GuidDefs.cpp compiled with INITGUID to emit all IID_I* constant definitions
API_OBJS = \
  $(O)/7zip_api.o \
  $(O)/GuidDefs.o

# Additional Windows + 7zip/Common objects needed at link time
EXTRA_OBJS = \
  $(O)/DLL.o \
  $(O)/ErrorMsg.o \
  $(O)/FileLink.o

OBJS = \
  $(C_OBJS) \
  $(COMMON_OBJS) \
  $(WIN_OBJS) \
  $(ZIP_COMMON_OBJS) \
  $(UI_COMMON_OBJS) \
  $(COMPRESS_OBJS) \
  $(CRYPTO_OBJS) \
  $(ARC_COMMON_OBJS) \
  $(ARC_7Z_OBJS) \
  $(ARC_OBJS) \
  $(API_OBJS) \
  $(EXTRA_OBJS) \
  $(O)/LzmaDecOpt.o

all: $(LIB_OUT)

$(LIB_OUT): $(OBJS)
	$(AR) rcs $@ $^
	@echo "Built: $@"

clean:
	rm -rf b/
