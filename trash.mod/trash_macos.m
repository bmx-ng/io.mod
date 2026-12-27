#import <Foundation/Foundation.h>
#include <brl.mod/blitz.mod/blitz.h>

int io_trash_mac(BBString *path, BBString **destination, BBString **problem) {
    @autoreleasepool {
        NSString *name = [NSString stringWithCharacters:path->buf length:path->length];
        NSURL *source = [NSURL fileURLWithPath:name isDirectory:NO];
        NSURL *result = nil;
        NSError *error = nil;
        BOOL ok = [[NSFileManager defaultManager] trashItemAtURL:source
                                              resultingItemURL:&result error:&error];
        if (ok && result.path)
            *destination = bbStringFromUTF8String((const unsigned char *)result.path.UTF8String);
        if (!ok && error)
            *problem = bbStringFromUTF8String((const unsigned char *)error.localizedDescription.UTF8String);
        return ok != NO;
    }
}
