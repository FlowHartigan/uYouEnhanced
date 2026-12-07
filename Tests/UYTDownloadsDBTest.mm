#import "UYTDownloadsDB.h"
#import "UYTLog.h"
#include <sqlite3.h>
#include <stdlib.h>

void UYTDebugInfo(NSString *, ...) {}
void UYTDebugErr(NSString *, ...) {}

static void require(BOOL ok, NSString *message) {
    if (!ok) {
        NSLog(@"FAILED: %@", message);
        exit(EXIT_FAILURE);
    }
}

static void sql(sqlite3 *db, const char *q) {
    require(sqlite3_exec(db, q, NULL, NULL, NULL) == SQLITE_OK, @"fixture SQL");
}

static void expectRow(sqlite3 *db, NSString *identifier, NSString *path, NSString *type) {
    sqlite3_stmt *stmt = NULL;
    require(sqlite3_prepare_v2(db, "SELECT path,type FROM downloads WHERE id = ?", -1, &stmt, NULL) == SQLITE_OK, @"row query");
    sqlite3_bind_text(stmt, 1, identifier.UTF8String, -1, SQLITE_TRANSIENT);
    require(sqlite3_step(stmt) == SQLITE_ROW, @"row exists");
    NSString *actualPath = [NSString stringWithUTF8String:(const char *)sqlite3_column_text(stmt, 0)];
    NSString *actualType = [NSString stringWithUTF8String:(const char *)sqlite3_column_text(stmt, 1)];
    require([path isEqualToString:actualPath] && [type isEqualToString:actualType], identifier);
    sqlite3_finalize(stmt);
}

int main() {
    @autoreleasepool {
        NSFileManager *fm = [NSFileManager defaultManager];
        NSString *dir = [NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
        NSString *dbPath = [dir stringByAppendingPathComponent:@"test.sqlite"];
        require([fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL], @"fixture directory");
        require(UYTDownloadsDBRepairLegacyMuxedPathsAt(dbPath, dir) == 0 && ![fm fileExistsAtPath:dbPath], @"does not create missing database");
        sqlite3 *db = NULL;
        require(sqlite3_open(dbPath.fileSystemRepresentation, &db) == SQLITE_OK, @"open database");

        sql(db, "CREATE TABLE downloads (id TEXT PRIMARY KEY, videoID TEXT, path TEXT, type TEXT)");
        sql(db, "INSERT INTO downloads VALUES ('muxed:v:clip.mp4','v','/old/container/Documents/uYou/Downloaded/clip.mp4','0')");
        sql(db, "INSERT INTO downloads VALUES ('muxed:m:missing.mp4','m','/old/container/Documents/uYou/Downloaded/missing.mp4','0')");
        sql(db, "INSERT INTO downloads VALUES ('native','v','/old/container/Documents/uYou/Downloaded/clip.mp4','0')");
        sql(db, "INSERT INTO downloads VALUES ('muxed:x:clip.mp4','x','/unrelated/clip.mp4','0')");
        sql(db, "INSERT INTO downloads VALUES ('muxed:good:clip.mp4','good','clip.mp4','1')");
        NSString *file = [dir stringByAppendingPathComponent:@"clip.mp4"];
        NSData *bytes = [@"placeholder file bytes" dataUsingEncoding:NSUTF8StringEncoding];
        require([bytes writeToFile:file atomically:YES], @"fixture file");
        require(UYTDownloadsDBRepairLegacyMuxedPathsAt(dbPath, dir) == 1, @"only matching legacy MP4 repaired");
        expectRow(db, @"muxed:v:clip.mp4", @"clip.mp4", @"1");
        expectRow(db, @"muxed:m:missing.mp4", @"/old/container/Documents/uYou/Downloaded/missing.mp4", @"0");
        expectRow(db, @"native", @"/old/container/Documents/uYou/Downloaded/clip.mp4", @"0");
        expectRow(db, @"muxed:x:clip.mp4", @"/unrelated/clip.mp4", @"0");
        expectRow(db, @"muxed:good:clip.mp4", @"clip.mp4", @"1");
        require(UYTDownloadsDBRepairLegacyMuxedPathsAt(dbPath, dir) == 0, @"runs twice safely");
        require([[NSData dataWithContentsOfFile:file] isEqualToData:bytes], @"media bytes unchanged");
        sqlite3_close(db);
        [fm removeItemAtPath:dir error:NULL];
        NSLog(@"Legacy MP4 database repair tests passed.");
        return EXIT_SUCCESS;
    }
}
