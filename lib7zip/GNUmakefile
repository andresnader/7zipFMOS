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

# Source root (one level up from lib7zip/)
SRC        = ..

# Base compiler flags
CFLAGS_BASE = $(MY_ARCH) -O2 \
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
	$(CC) $(MY_ARCH) -c -o $@ $<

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
  $(O)/XzIn.o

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
  $(O)/System.o \
  $(O)/TimeUtils.o

# 7zip common (engine layer)
ZIP_COMMON_OBJS = \
  $(O)/CreateCoder.o \
  $(O)/CWrappers.o \
  $(O)/FilePathAutoRename.o \
  $(O)/FileStreams.o \
  $(O)/FilterCoder.o \
  $(O)/LimitedStreams.o \
  $(O)/MethodId.o \
  $(O)/MethodProps.o \
  $(O)/MultiOutStream.o \
  $(O)/ProgressMt.o \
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
# BZip2Decoder, BZip2Encoder, BZip2Register, BZip2Crc are in CPP/7zip/Compress/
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
  $(O)/PpmdDecoder.o \
  $(O)/PpmdEncoder.o \
  $(O)/PpmdRegister.o \
  $(O)/ZDecoder.o \
  $(O)/ZlibDecoder.o \
  $(O)/ZlibEncoder.o

# Crypto
CRYPTO_OBJS = \
  $(O)/7zAes.o \
  $(O)/7zAesRegister.o \
  $(O)/MyAes.o \
  $(O)/MyAesReg.o \
  $(O)/RandGen.o \
  $(O)/WzAes.o \
  $(O)/ZipCrypto.o \
  $(O)/ZipStrong.o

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
  $(O)/RarHandler.o

# Our C API bridge object (source in lib7zip/ dir, found via vpath ".")
API_OBJS = \
  $(O)/7zip_api.o

OBJS = \
  $(C_OBJS) \
  $(COMMON_OBJS) \
  $(WIN_OBJS) \
  $(ZIP_COMMON_OBJS) \
  $(UI_COMMON_OBJS) \
  $(COMPRESS_OBJS) \
  $(CRYPTO_OBJS) \
  $(ARC_OBJS) \
  $(API_OBJS) \
  $(O)/LzmaDecOpt.o

all: $(LIB_OUT)

$(LIB_OUT): $(OBJS)
	$(AR) rcs $@ $^
	@echo "Built: $@"

clean:
	rm -rf b/
