#import <AppKit/AppKit.h>
#include <limits.h>
#include <brl.mod/blitz.mod/blitz.h>

static NSString *const cutType = @"org.blitzmax.fileclipboard.cut";

static NSString *stringOf(BBString *value) {
    return [NSString stringWithCharacters:value->buf length:value->length];
}
static NSPasteboard *boardFor(BBString *name) {
    return name->length ? [NSPasteboard pasteboardWithName:stringOf(name)] : NSPasteboard.generalPasteboard;
}
static NSURL *fileURL(BBArray *paths, int index) {
    BBString **values = BBARRAYDATA(paths,paths->dims);
    return [NSURL fileURLWithPath:stringOf(values[index]) isDirectory:NO];
}

BBArray *io_file_read(BBString *name, int *cut, BBInt64 *revision) {
    @autoreleasepool {
        NSPasteboard *board = boardFor(name);
        NSInteger stamp = board.changeCount;
        NSArray *urls = [board readObjectsForClasses:@[NSURL.class]
                            options:@{NSPasteboardURLReadingFileURLsOnlyKey:@YES}];
        if (!urls.count || urls.count > INT_MAX) return &bbEmptyArray;
        BBArray *result = bbArrayNew1D("$",(int)urls.count);
        BBString **values = BBARRAYDATA(result,result->dims);
        int i = 0;
        for (NSURL *url in urls) {
            if (!url.isFileURL || (url.host.length && ![url.host isEqual:@"localhost"])) return &bbEmptyArray;
            // Preserve embedded NULs so the shared path validator can reject them.
            NSData *path = [url.path dataUsingEncoding:NSUTF8StringEncoding];
            if (!path.length || path.length > INT_MAX) return &bbEmptyArray;
            values[i++] = bbStringFromUTF8Bytes(path.bytes, (int)path.length);
        }
        *cut = [[board stringForType:cutType] isEqual:@"move"];
        *revision = stamp;
        return board.changeCount==stamp ? result : &bbEmptyArray;
    }
}

int io_file_write(BBString *name, BBArray *paths, int cut, BBInt64 expected) {
    @autoreleasepool {
        NSPasteboard *board = boardFor(name);
        if (!board) return 0;
        NSMutableArray *items = [NSMutableArray array];
        for (int i=0;i<paths->scales[0];++i) {
            NSPasteboardItem *item = [[NSPasteboardItem alloc] init];
            [item setString:fileURL(paths,i).absoluteString forType:NSPasteboardTypeFileURL];
            if (cut) [item setString:@"move" forType:cutType];
            [items addObject:item];
#if !__has_feature(objc_arc)
            [item release];
#endif
        }
        if (expected>=0 && board.changeCount!=expected) return 0;
        [board clearContents];
        return !items.count || [board writeObjects:items];
    }
}

@interface IOFileDragSource : NSObject<NSDraggingSource>
@end
@implementation IOFileDragSource
- (NSDragOperation)draggingSession:(NSDraggingSession *)session sourceOperationMaskForDraggingContext:(NSDraggingContext)context {
    return NSDragOperationCopy;
}
@end

int io_file_drag(BBArray *paths) {
    @autoreleasepool {
        NSView *view = NSApp.keyWindow.contentView;
        if (!view || !(NSEvent.pressedMouseButtons & 1)) return 0;
        NSPoint where = view.window.mouseLocationOutsideOfEventStream;
        NSEvent *event = [NSEvent mouseEventWithType:NSEventTypeLeftMouseDragged location:where
            modifierFlags:NSEvent.modifierFlags timestamp:NSProcessInfo.processInfo.systemUptime
            windowNumber:view.window.windowNumber context:nil eventNumber:0 clickCount:1 pressure:1];
        NSPoint point = [view convertPoint:where fromView:nil];
        NSMutableArray *items = [NSMutableArray array];
        for (int i=0;i<paths->scales[0];++i) {
            NSURL *url = fileURL(paths,i);
            NSDraggingItem *item = [[NSDraggingItem alloc] initWithPasteboardWriter:url];
            [item setDraggingFrame:NSMakeRect(point.x-16,point.y-16,32,32)
                          contents:[NSWorkspace.sharedWorkspace iconForFile:url.path]];
            [items addObject:item];
#if !__has_feature(objc_arc)
            [item release];
#endif
        }
        static IOFileDragSource *source;
        if (!source) source = [[IOFileDragSource alloc] init];
        NSDraggingSession *session = [view beginDraggingSessionWithItems:items event:event source:source];
        session.draggingFormation = NSDraggingFormationStack;
        return session!=nil;
    }
}
