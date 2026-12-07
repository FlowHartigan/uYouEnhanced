#import "UYTDownloadsDB.h"
#import "UYTLog.h"
#import <sqlite3.h>

static NSString *UYTDownloadsDBPath(void) {
    NSString *docs = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
    NSString *dir = [docs stringByAppendingPathComponent:@"uYou"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    return [dir stringByAppendingPathComponent:@"uyoudb.sqlite"];
}

static BOOL UYTDownloadsDBInsertAtPath(NSString *dbPath,
                                       NSString *rowID,
                                       NSString *videoID,
                                       NSString *title,
                                       NSString *channel,
                                       NSString *channelURL,
                                       NSString *qualityLabel,
                                       NSString *typeAndQuality,
                                       unsigned long long size,
                                       NSTimeInterval duration,
                                       NSString *type,
                                       NSString *path) {
    sqlite3 *db = NULL;
    if (sqlite3_open([dbPath UTF8String], &db) != SQLITE_OK) {
        UYTDebugErr(@"[UYTPipeline] uyoudb.sqlite open failed at %@: %s", dbPath, sqlite3_errmsg(db));
        if (db) sqlite3_close(db);
        return NO;
    }

    const char *createSQL =
        "CREATE TABLE IF NOT EXISTS downloads ("
        "id TEXT PRIMARY KEY, videoID TEXT, title TEXT, channel TEXT, "
        "channelURL TEXT, qualityLabel TEXT, typeAndQuality TEXT, size TEXT, "
        "duration TEXT, type TEXT, path TEXT, lyrics TEXT, timestamp DATETIME)";
    char *createErr = NULL;
    if (sqlite3_exec(db, createSQL, NULL, NULL, &createErr) != SQLITE_OK) {
        UYTDebugErr(@"[UYTPipeline] uyoudb.sqlite CREATE TABLE failed: %s", createErr);
        sqlite3_free(createErr);
        sqlite3_close(db);
        return NO;
    }

    const char *insertSQL =
        "INSERT OR IGNORE INTO downloads "
        "(id, videoID, title, channel, channelURL, qualityLabel, typeAndQuality, "
        "size, duration, type, path, lyrics, timestamp) "
        "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)";
    sqlite3_stmt *stmt = NULL;
    if (sqlite3_prepare_v2(db, insertSQL, -1, &stmt, NULL) != SQLITE_OK) {
        UYTDebugErr(@"[UYTPipeline] uyoudb.sqlite prepare failed: %s", sqlite3_errmsg(db));
        sqlite3_close(db);
        return NO;
    }

    NSDateFormatter *fmt = [NSDateFormatter new];
    fmt.dateFormat = @"yyyy-MM-dd HH:mm";
    NSString *timestamp = [fmt stringFromDate:[NSDate date]];

    NSArray<NSString *> *values = @[
        rowID.length ? rowID : videoID,
        videoID,
        title ?: @"",
        channel ?: @"",
        channelURL ?: @"",
        qualityLabel ?: @"",
        typeAndQuality ?: @"",
        [NSString stringWithFormat:@"%llu", size],
        [NSString stringWithFormat:@"%.0f", duration],
        type ?: @"0",
        path,
        @"",
        timestamp,
    ];
    for (NSUInteger i = 0; i < values.count; i++) {
        sqlite3_bind_text(stmt, (int)(i + 1), [values[i] UTF8String], -1, SQLITE_TRANSIENT);
    }

    BOOL ok = (sqlite3_step(stmt) == SQLITE_DONE);
    if (ok && sqlite3_changes(db) == 0) {
        sqlite3_stmt *existing = NULL;
        ok = sqlite3_prepare_v2(db, "SELECT 1 FROM downloads WHERE id = ? AND videoID = ? AND path = ?",
                               -1, &existing, NULL) == SQLITE_OK;
        if (ok) {
            sqlite3_bind_text(existing, 1, [values[0] UTF8String], -1, SQLITE_TRANSIENT);
            sqlite3_bind_text(existing, 2, [videoID UTF8String], -1, SQLITE_TRANSIENT);
            sqlite3_bind_text(existing, 3, [path UTF8String], -1, SQLITE_TRANSIENT);
            ok = sqlite3_step(existing) == SQLITE_ROW;
        }
        sqlite3_finalize(existing);
    }
    if (!ok) UYTDebugErr(@"[UYTPipeline] uyoudb.sqlite insert failed for %@ at %@: %s", videoID, dbPath, sqlite3_errmsg(db));
    else UYTDebugInfo(@"[UYTPipeline] uyoudb.sqlite insert OK for %@ at %@ -> %@", videoID, dbPath, path);

    sqlite3_finalize(stmt);
    sqlite3_close(db);
    return ok;
}

BOOL UYTDownloadsDBInsertCompleted(NSString *rowID,
                                   NSString *videoID,
                                   NSString *title,
                                   NSString *channel,
                                   NSString *channelURL,
                                   NSString *qualityLabel,
                                   NSString *typeAndQuality,
                                   unsigned long long size,
                                   NSTimeInterval duration,
                                   NSString *type,
                                   NSString *path) {
    if (!videoID.length || !path.length) return NO;
    NSString *dbPath = UYTDownloadsDBPath();
    NSString *dir = [dbPath.stringByDeletingLastPathComponent stringByAppendingPathComponent:@"Downloaded"];
    if (![path.stringByDeletingLastPathComponent.stringByStandardizingPath isEqualToString:dir.stringByStandardizingPath]) return NO;
    // DownloadedVC prefixes the current downloads folder when loading a row.
    return UYTDownloadsDBInsertAtPath(dbPath, rowID, videoID, title, channel, channelURL,
                                      qualityLabel, typeAndQuality, size, duration, type, path.lastPathComponent);
}


NSUInteger UYTDownloadsDBRepairLegacyMuxedPathsAt(NSString *dbPath, NSString *downloadsDirectory) {
    if (!dbPath.length || !downloadsDirectory.length) return 0;
    sqlite3 *db = NULL;
    if (sqlite3_open_v2(dbPath.fileSystemRepresentation, &db, SQLITE_OPEN_READWRITE, NULL) != SQLITE_OK) {
        if (db) sqlite3_close(db);
        return 0;
    }
    const char *selectSQL = "SELECT id, videoID, path FROM downloads WHERE id LIKE 'muxed:%' AND type = '0' AND path LIKE '/%'";
    const char *updateSQL = "UPDATE downloads SET path = ?, type = '1' WHERE id = ? AND path = ? AND type = '0'";
    sqlite3_stmt *rows = NULL, *update = NULL;
    NSMutableArray<NSArray<NSString *> *> *legacy = [NSMutableArray array];
    if (sqlite3_prepare_v2(db, selectSQL, -1, &rows, NULL) == SQLITE_OK) {
        int result;
        while ((result = sqlite3_step(rows)) == SQLITE_ROW) {
            const unsigned char *rawID = sqlite3_column_text(rows, 0);
            const unsigned char *rawVideo = sqlite3_column_text(rows, 1);
            const unsigned char *rawPath = sqlite3_column_text(rows, 2);
            if (!rawID || !rawVideo || !rawPath) continue;
            NSString *identifier = [NSString stringWithUTF8String:(const char *)rawID];
            NSString *videoID = [NSString stringWithUTF8String:(const char *)rawVideo];
            NSString *oldPath = [NSString stringWithUTF8String:(const char *)rawPath];
            NSString *name = oldPath.lastPathComponent;
            if (!videoID.length || ![name.pathExtension.lowercaseString isEqualToString:@"mp4"]) continue;
            if (![identifier isEqualToString:[NSString stringWithFormat:@"muxed:%@:%@", videoID, name]]) continue;
            if (![oldPath.stringByDeletingLastPathComponent hasSuffix:@"/Documents/uYou/Downloaded"]) continue;
            NSString *current = [downloadsDirectory stringByAppendingPathComponent:name];
            NSDictionary *attributes = [[NSFileManager defaultManager] attributesOfItemAtPath:current error:NULL];
            if (![attributes.fileType isEqualToString:NSFileTypeRegular] || attributes.fileSize == 0) continue;
            [legacy addObject:@[name, identifier, oldPath]];
        }
        if (result != SQLITE_DONE) [legacy removeAllObjects];
    }
    sqlite3_finalize(rows);

    NSUInteger repaired = 0;
    if (legacy.count && sqlite3_prepare_v2(db, updateSQL, -1, &update, NULL) == SQLITE_OK) {
        for (NSArray<NSString *> *columns in legacy) {
            sqlite3_reset(update);
            sqlite3_clear_bindings(update);
            for (NSUInteger i = 0; i < columns.count; i++) {
                sqlite3_bind_text(update, (int)i + 1, [columns[i] UTF8String], -1, SQLITE_TRANSIENT);
            }
            if (sqlite3_step(update) == SQLITE_DONE && sqlite3_changes(db) == 1) repaired++;
        }
    }
    sqlite3_finalize(update);
    sqlite3_close(db);
    if (repaired) UYTDebugInfo(@"[UYTPipeline] repaired %lu legacy MP4 entries", (unsigned long)repaired);
    return repaired;
}

void UYTDownloadsDBRepairLegacyMuxedPaths(void) {
    NSString *dbPath = UYTDownloadsDBPath();
    NSString *dir = [dbPath.stringByDeletingLastPathComponent stringByAppendingPathComponent:@"Downloaded"];
    UYTDownloadsDBRepairLegacyMuxedPathsAt(dbPath, dir);
}
