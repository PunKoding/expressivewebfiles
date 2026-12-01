#import "EWFI18n.h"

@implementation EWFI18n

+ (NSString *)currentLanguageCode {
    NSArray<NSString *> *langs = [NSLocale preferredLanguages];
    NSString *first = langs.firstObject.lowercaseString ?: @"en";
    if ([first hasPrefix:@"es"]) return @"es";
    if ([first hasPrefix:@"de"]) return @"de";
    if ([first hasPrefix:@"fr"]) return @"fr";
    if ([first hasPrefix:@"ja"]) return @"ja";
    if ([first hasPrefix:@"zh"]) return @"zh";
    return @"en";
}

+ (NSDictionary<NSString *, NSDictionary<NSString *, NSString *> *> *)strings {
    static NSDictionary *dict = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        dict = @{
            @"tab_server": @{
                @"es": @"Servidor", @"en": @"Server", @"de": @"Server",
                @"fr": @"Serveur", @"ja": @"サーバー", @"zh": @"服务器"
            },
            @"tab_files": @{
                @"es": @"Archivos", @"en": @"Files", @"de": @"Dateien",
                @"fr": @"Fichiers", @"ja": @"ファイル", @"zh": @"文件"
            },
            @"tab_storage": @{
                @"es": @"Almacenamiento", @"en": @"Storage", @"de": @"Speicher",
                @"fr": @"Stockage", @"ja": @"ストレージ", @"zh": @"存储"
            },
            @"tab_settings": @{
                @"es": @"Ajustes", @"en": @"Settings", @"de": @"Einstellungen",
                @"fr": @"Paramètres", @"ja": @"設定", @"zh": @"设置"
            },
            @"server_running": @{
                @"es": @"Servidor activo", @"en": @"Server running", @"de": @"Server aktiv",
                @"fr": @"Serveur actif", @"ja": @"サーバー稼働中", @"zh": @"服务器运行中"
            },
            @"server_stopped": @{
                @"es": @"Servidor detenido", @"en": @"Server stopped", @"de": @"Server gestoppt",
                @"fr": @"Serveur arrêté", @"ja": @"サーバー停止中", @"zh": @"服务器已停止"
            },
            @"start_server": @{
                @"es": @"Iniciar servidor", @"en": @"Start server", @"de": @"Server starten",
                @"fr": @"Démarrer le serveur", @"ja": @"サーバー開始", @"zh": @"启动服务器"
            },
            @"stop_server": @{
                @"es": @"Detener servidor", @"en": @"Stop server", @"de": @"Server stoppen",
                @"fr": @"Arrêter le serveur", @"ja": @"サーバー停止", @"zh": @"停止服务器"
            },
            @"open_browser_hint": @{
                @"es": @"Abre en el navegador", @"en": @"Open in browser", @"de": @"Im Browser öffnen",
                @"fr": @"Ouvrir dans le navigateur", @"ja": @"ブラウザで開く", @"zh": @"在浏览器中打开"
            },
            @"copy_url": @{
                @"es": @"Copiar URL", @"en": @"Copy URL", @"de": @"URL kopieren",
                @"fr": @"Copier l'URL", @"ja": @"URLをコピー", @"zh": @"复制网址"
            },
            @"copied": @{
                @"es": @"Copiado al portapapeles", @"en": @"Copied to clipboard", @"de": @"In Zwischenablage kopiert",
                @"fr": @"Copié dans le presse-papiers", @"ja": @"コピーしました", @"zh": @"已复制到剪贴板"
            },
            @"download_speed": @{
                @"es": @"Bajada", @"en": @"Download", @"de": @"Download",
                @"fr": @"Téléchargement", @"ja": @"ダウンロード", @"zh": @"下载"
            },
            @"upload_speed": @{
                @"es": @"Subida", @"en": @"Upload", @"de": @"Upload",
                @"fr": @"Envoi", @"ja": @"アップロード", @"zh": @"上传"
            },
            @"recent_transfers": @{
                @"es": @"Transferencias recientes", @"en": @"Recent transfers", @"de": @"Letzte Übertragungen",
                @"fr": @"Transferts récents", @"ja": @"最近の転送", @"zh": @"最近传输"
            },
            @"no_transfers": @{
                @"es": @"Sin transferencias todavía", @"en": @"No transfers yet", @"de": @"Noch keine Übertragungen",
                @"fr": @"Aucun transfert pour l'instant", @"ja": @"転送はまだありません", @"zh": @"暂无传输"
            },
            @"vol_documents": @{
                @"es": @"Documentos", @"en": @"Documents", @"de": @"Dokumente",
                @"fr": @"Documents", @"ja": @"書類", @"zh": @"文档"
            },
            @"vol_photos": @{
                @"es": @"Fotos", @"en": @"Photos", @"de": @"Fotos",
                @"fr": @"Photos", @"ja": @"写真", @"zh": @"照片"
            },
            @"photos_all": @{
                @"es": @"Todas las fotos", @"en": @"All Photos", @"de": @"Alle Fotos",
                @"fr": @"Toutes les photos", @"ja": @"すべての写真", @"zh": @"所有照片"
            },
            @"photos_favorites": @{
                @"es": @"Favoritos", @"en": @"Favorites", @"de": @"Favoriten",
                @"fr": @"Favoris", @"ja": @"お気に入り", @"zh": @"个人收藏"
            },
            @"photos_videos": @{
                @"es": @"Vídeos", @"en": @"Videos", @"de": @"Videos",
                @"fr": @"Vidéos", @"ja": @"ビデオ", @"zh": @"视频"
            },
            @"photos_screenshots": @{
                @"es": @"Capturas", @"en": @"Screenshots", @"de": @"Bildschirmfotos",
                @"fr": @"Captures", @"ja": @"スクリーンショット", @"zh": @"截屏"
            },
            @"photos_access_title": @{
                @"es": @"Acceso a Fotos necesario", @"en": @"Photos Access Needed", @"de": @"Fotozugriff erforderlich",
                @"fr": @"Accès aux photos requis", @"ja": @"写真へのアクセスが必要", @"zh": @"需要访问照片"
            },
            @"photos_access_msg": @{
                @"es": @"Concede permiso de Fototeca para explorar, descargar o subir fotos y vídeos.",
                @"en": @"Grant Photo Library permission to browse, download, or upload photos and videos.",
                @"de": @"Erteile den Foto-Zugriff, um Fotos und Videos anzusehen und zu übertragen.",
                @"fr": @"Autorisez l'accès à la photothèque pour parcourir et transférer vos photos et vidéos.",
                @"ja": @"写真や動画を閲覧・転送するには写真ライブラリへのアクセス許可が必要です。",
                @"zh": @"请授予照片图库权限，以便浏览、下载和上传照片与视频。"
            },
            @"grant_access": @{
                @"es": @"Conceder permiso", @"en": @"Grant access", @"de": @"Zugriff erlauben",
                @"fr": @"Autoriser l'accès", @"ja": @"許可する", @"zh": @"授予权限"
            },
            @"open_settings": @{
                @"es": @"Abrir Ajustes de iOS", @"en": @"Open iOS Settings", @"de": @"iOS-Einstellungen öffnen",
                @"fr": @"Ouvrir Réglages iOS", @"ja": @"iOS設定を開く", @"zh": @"打开 iOS 设置"
            },
            @"search_placeholder": @{
                @"es": @"Buscar archivos o fotos...", @"en": @"Search files or photos...", @"de": @"Dateien oder Fotos suchen...",
                @"fr": @"Rechercher des fichiers ou photos...", @"ja": @"ファイルや写真を検索...", @"zh": @"搜索文件或照片..."
            },
            @"new_folder": @{
                @"es": @"Nueva carpeta", @"en": @"New folder", @"de": @"Neuer Ordner",
                @"fr": @"Nouveau dossier", @"ja": @"新規フォルダ", @"zh": @"新建文件夹"
            },
            @"new_file": @{
                @"es": @"Nuevo archivo", @"en": @"New file", @"de": @"Neue Datei",
                @"fr": @"Nouveau fichier", @"ja": @"新規ファイル", @"zh": @"新建文件"
            },
            @"import_files": @{
                @"es": @"Importar de Archivos", @"en": @"Import from Files", @"de": @"Aus Dateien importieren",
                @"fr": @"Importer depuis Fichiers", @"ja": @"「ファイル」から読み込む", @"zh": @"从“文件”导入"
            },
            @"select": @{
                @"es": @"Seleccionar", @"en": @"Select", @"de": @"Auswählen",
                @"fr": @"Sélectionner", @"ja": @"選択", @"zh": @"选择"
            },
            @"done": @{
                @"es": @"Listo", @"en": @"Done", @"de": @"Fertig",
                @"fr": @"Terminé", @"ja": @"完了", @"zh": @"完成"
            },
            @"cancel": @{
                @"es": @"Cancelar", @"en": @"Cancel", @"de": @"Abbrechen",
                @"fr": @"Annuler", @"ja": @"キャンセル", @"zh": @"取消"
            },
            @"ok": @{
                @"es": @"Aceptar", @"en": @"OK", @"de": @"OK",
                @"fr": @"OK", @"ja": @"OK", @"zh": @"确定"
            },
            @"delete": @{
                @"es": @"Eliminar", @"en": @"Delete", @"de": @"Löschen",
                @"fr": @"Supprimer", @"ja": @"削除", @"zh": @"删除"
            },
            @"rename": @{
                @"es": @"Renombrar", @"en": @"Rename", @"de": @"Umbenennen",
                @"fr": @"Renommer", @"ja": @"名前変更", @"zh": @"重命名"
            },
            @"copy": @{
                @"es": @"Copiar", @"en": @"Copy", @"de": @"Kopieren",
                @"fr": @"Copier", @"ja": @"コピー", @"zh": @"复制"
            },
            @"move": @{
                @"es": @"Mover", @"en": @"Move", @"de": @"Verschieben",
                @"fr": @"Déplacer", @"ja": @"移動", @"zh": @"移动"
            },
            @"paste_here": @{
                @"es": @"Pegar aquí (%@)", @"en": @"Paste here (%@)", @"de": @"Hier einfügen (%@)",
                @"fr": @"Coller ici (%@)", @"ja": @"ここに貼り付け (%@)", @"zh": @"粘贴到此 (%@)"
            },
            @"compress_zip": @{
                @"es": @"Comprimir ZIP", @"en": @"Compress ZIP", @"de": @"ZIP komprimieren",
                @"fr": @"Compresser ZIP", @"ja": @"ZIP圧縮", @"zh": @"压缩为 ZIP"
            },
            @"extract_here": @{
                @"es": @"Extraer aquí", @"en": @"Extract here", @"de": @"Hier entpacken",
                @"fr": @"Extraire ici", @"ja": @"ここに展開", @"zh": @"解压到此处"
            },
            @"share": @{
                @"es": @"Compartir / Guardar", @"en": @"Share / Save", @"de": @"Teilen / Sichern",
                @"fr": @"Partager / Enregistrer", @"ja": @"共有 / 保存", @"zh": @"共享 / 存储"
            },
            @"properties": @{
                @"es": @"Propiedades y hashes", @"en": @"Properties & hashes", @"de": @"Eigenschaften & Hashes",
                @"fr": @"Propriétés & empreintes", @"ja": @"プロパティとハッシュ", @"zh": @"属性与哈希值"
            },
            @"mark_delete": @{
                @"es": @"Marcar para eliminar", @"en": @"Mark for deletion", @"de": @"Zum Löschen markieren",
                @"fr": @"Marquer pour suppression", @"ja": @"削除対象に追加", @"zh": @"标记为待删除"
            },
            @"marked_delete": @{
                @"es": @"Marcado para eliminar", @"en": @"Marked for deletion", @"de": @"Zum Löschen markiert",
                @"fr": @"Marqué pour suppression", @"ja": @"削除マーク済み", @"zh": @"已标记删除"
            },
            @"view_marked_list": @{
                @"es": @"Ver lista (%@)", @"en": @"View list (%@)", @"de": @"Liste (%@)",
                @"fr": @"Voir liste (%@)", @"ja": @"リスト (%@)", @"zh": @"查看列表 (%@)"
            },
            @"delete_all_marked": @{
                @"es": @"Eliminar todo (%@)", @"en": @"Delete all (%@)", @"de": @"Alle löschen (%@)",
                @"fr": @"Tout supprimer (%@)", @"ja": @"すべて削除 (%@)", @"zh": @"全部删除 (%@)"
            },
            @"analyze_again": @{
                @"es": @"Analizar", @"en": @"Analyze", @"de": @"Analysieren",
                @"fr": @"Analyser", @"ja": @"分析", @"zh": @"分析"
            },
            @"largest_files": @{
                @"es": @"Archivos más grandes", @"en": @"Largest files", @"de": @"Größte Dateien",
                @"fr": @"Fichiers les plus volumineux", @"ja": @"最大ファイル", @"zh": @"最大文件"
            },
            @"web_auth": @{
                @"es": @"Contraseña del portal web", @"en": @"Web portal password", @"de": @"Webportal-Passwort",
                @"fr": @"Mot de passe du portail web", @"ja": @"Webポータルのパスワード", @"zh": @"Web 门户密码"
            },
            @"keep_awake": @{
                @"es": @"Mantener pantalla activa", @"en": @"Keep screen awake", @"de": @"Bildschirm wach halten",
                @"fr": @"Garder l'écran allumé", @"ja": @"画面をスリープしない", @"zh": @"保持屏幕常亮"
            },
            @"ios_files_hint": @{
                @"es": @"La carpeta Documentos aparece en la app Archivos -> En mi iPhone -> Expressive Web Files.",
                @"en": @"The Documents folder is visible in the iOS Files app -> On My iPhone -> Expressive Web Files.",
                @"de": @"Der Ordner Dokumente ist in der Dateien-App -> Auf meinem iPhone -> Expressive Web Files sichtbar.",
                @"fr": @"Le dossier Documents est accessible dans l'app Fichiers -> Sur mon iPhone -> Expressive Web Files.",
                @"ja": @"「書類」フォルダはiOSの「ファイル」アプリ -> このiPhone内 -> Expressive Web Files から直接アクセスできます。",
                @"zh": @"“文档”文件夹可在 iOS “文件” App -> 我的 iPhone -> Expressive Web Files 中直接访问。"
            },
            @"about": @{
                @"es": @"Acerca de", @"en": @"About", @"de": @"Über",
                @"fr": @"À propos", @"ja": @"このアプリについて", @"zh": @"关于"
            },
            @"skin_auto": @{
                @"es": @"Automático (iOS)", @"en": @"Automatic (iOS)", @"de": @"Automatisch (iOS)",
                @"fr": @"Automatique (iOS)", @"ja": @"自動 (iOS)", @"zh": @"自动 (iOS)"
            },
            @"skin_ios6": @{
                @"es": @"iOS 6 Esqueumórfico (Aqua)", @"en": @"iOS 6 Skeuomorphic (Aqua)", @"de": @"iOS 6 Skeuomorph (Aqua)",
                @"fr": @"iOS 6 Skeuomorphe (Aqua)", @"ja": @"iOS 6 スキューモーフィック", @"zh": @"iOS 6 拟物化 (Aqua)"
            },
            @"theme_design": @{
                @"es": @"Diseño camaleónico", @"en": @"Chameleon design", @"de": @"Chamäleon-Design",
                @"fr": @"Design caméléon", @"ja": @"カメレオンデザイン", @"zh": @"变色龙设计"
            },
            @"theme_color": @{
                @"es": @"Color Material You", @"en": @"Material You color", @"de": @"Material You-Farbe",
                @"fr": @"Couleur Material You", @"ja": @"Material You カラー", @"zh": @"Material You 配色"
            },
            @"appearance_mode": @{
                @"es": @"Apariencia", @"en": @"Appearance", @"de": @"Erscheinungsbild",
                @"fr": @"Apparence", @"ja": @"外観モード", @"zh": @"外观"
            },
            @"live_notifications": @{
                @"es": @"Notificaciones y Live Activity", @"en": @"Live notifications & Activity", @"de": @"Live-Mitteilungen & Aktivität",
                @"fr": @"Notifications & Live Activity", @"ja": @"ライブ通知とアクティビティ", @"zh": @"实时通知与灵动岛"
            },
            @"photos_tab_all": @{
                @"es": @"Fototeca", @"en": @"Library", @"de": @"Mediathek",
                @"fr": @"Photothèque", @"ja": @"ライブラリ", @"zh": @"图库"
            },
            @"photos_tab_albums": @{
                @"es": @"Álbumes", @"en": @"Albums", @"de": @"Alben",
                @"fr": @"Albums", @"ja": @"アルバム", @"zh": @"相簿"
            },
            @"new_album": @{
                @"es": @"Nuevo álbum", @"en": @"New album", @"de": @"Neues Album",
                @"fr": @"Nouvel album", @"ja": @"新規アルバム", @"zh": @"新建相簿"
            },
            @"add_to_album": @{
                @"es": @"Añadir a álbum", @"en": @"Add to album", @"de": @"Zu Album hinzufügen",
                @"fr": @"Ajouter à l'album", @"ja": @"アルバムに追加", @"zh": @"添加到相簿"
            },
            @"copy_to_docs": @{
                @"es": @"Copiar a Documentos", @"en": @"Copy to Documents", @"de": @"In Dokumente kopieren",
                @"fr": @"Copier vers Documents", @"ja": @"書類にコピー", @"zh": @"复制到文档"
            },
            @"duplicate_photo": @{
                @"es": @"Duplicar", @"en": @"Duplicate", @"de": @"Duplizieren",
                @"fr": @"Dupliquer", @"ja": @"複製", @"zh": @"复制照片"
            },
            @"photo_exif": @{
                @"es": @"Detalles EXIF", @"en": @"EXIF details", @"de": @"EXIF-Details",
                @"fr": @"Détails EXIF", @"ja": @"EXIF情報", @"zh": @"EXIF 详情"
            },
            @"widgets_title": @{
                @"es": @"Widgets de acceso rápido", @"en": @"Quick Widgets", @"de": @"Schnell-Widgets",
                @"fr": @"Widgets rapides", @"ja": @"クイックウィジェット", @"zh": @"快捷小组件"
            }
        };
    });
    return dict;
}

+ (NSString *)tr:(NSString *)key {
    NSDictionary *entry = [self strings][key];
    if (!entry) return key;
    NSString *lang = [self currentLanguageCode];
    return entry[lang] ?: entry[@"en"] ?: key;
}

+ (NSString *)tr:(NSString *)key withArgs:(NSArray<NSString *> *)args {
    NSString *tmpl = [self tr:key];
    for (NSString *arg in args) {
        NSRange r = [tmpl rangeOfString:@"%@"];
        if (r.location != NSNotFound) {
            tmpl = [tmpl stringByReplacingCharactersInRange:r withString:arg ?: @""];
        }
    }
    return tmpl;
}

+ (NSString *)formatBytes:(uint64_t)bytes {
    if (bytes < 1024ULL) return [NSString stringWithFormat:@"%llu B", bytes];
    double kb = bytes / 1024.0;
    if (kb < 1024.0) return [NSString stringWithFormat:@"%.1f KB", kb];
    double mb = kb / 1024.0;
    if (mb < 1024.0) return [NSString stringWithFormat:@"%.1f MB", mb];
    double gb = mb / 1024.0;
    return [NSString stringWithFormat:@"%.2f GB", gb];
}

+ (NSString *)formatSpeed:(uint64_t)bytesPerSec {
    return [NSString stringWithFormat:@"%@/s", [self formatBytes:bytesPerSec]];
}

@end
