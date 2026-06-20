#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// Progress block: processed and total bytes. Return YES to continue, NO to cancel.
typedef BOOL (^SZProgressBlock)(uint64_t processed, uint64_t total);

@interface SZEntry : NSObject
@property (readonly) NSString* path;
@property (readonly) uint64_t  size;
@property (readonly) uint64_t  compressedSize;
@property (readonly) uint32_t  crc;
@property (readonly) BOOL      isDirectory;
@end

@interface SZArchive : NSObject

// Returns nil and sets error on failure.
- (nullable instancetype)initWithPath:(NSString*)path error:(NSError**)error NS_SWIFT_NOTHROW;

// All entries in the archive (populated at init).
@property (readonly) NSArray<SZEntry*>* entries;

// The path this archive was opened from.
@property (readonly) NSString* path;

// Extract all entries to destDir. progress may be nil.
// password: nil or @"" means no password (only 7z and zip entries need it)
- (BOOL)extractTo:(NSString*)destDir
         password:(nullable NSString*)password
         progress:(nullable SZProgressBlock)progress
            error:(NSError**)error NS_SWIFT_NOTHROW;

// Compress files/dirs into a new archive at outPath.
// format: @"7z", @"zip", @"tar", @"gzip", @"bzip2", @"xz"
// level: 0=store 1=fastest 3=fast 5=normal 7=maximum 9=ultra (-1=default)
// password: nil or @"" means no encryption (only 7z and zip support it)
+ (BOOL)compress:(NSArray<NSString*>*)paths
              to:(NSString*)outPath
          format:(NSString*)format
           level:(int)level
        password:(nullable NSString*)password
        progress:(nullable SZProgressBlock)progress
           error:(NSError**)error NS_SWIFT_NOTHROW;

@end

NS_ASSUME_NONNULL_END
