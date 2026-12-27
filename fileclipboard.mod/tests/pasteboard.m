#import <AppKit/AppKit.h>
#include <brl.mod/blitz.mod/blitz.h>

int io_test_native(BBString *name) {
    @autoreleasepool {
        NSPasteboard *board = [NSPasteboard pasteboardWithName:
            [NSString stringWithCharacters:name->buf length:name->length]];
        NSArray<NSURL *> *urls = [board readObjectsForClasses:@[NSURL.class]
            options:@{NSPasteboardURLReadingFileURLsOnlyKey:@YES}];
        if (urls.count!=2 || ![urls[0].path isEqual:@"/tmp/α beta.txt"] ||
            ![urls[1].path isEqual:@"/tmp/Second #2"]) return 0;
        [board clearContents];
        return [board writeObjects:@[[NSURL fileURLWithPath:@"/tmp/from Finder.txt"]]];
    }
}
