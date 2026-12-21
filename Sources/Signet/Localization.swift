import Foundation

/// Interface language, taken from the system language (Settings › General › Language & Region).
enum Lang: String {
    case en, fr, es, de, ja

    static let current: Lang = {
        for identifier in Locale.preferredLanguages {
            let code = Locale(identifier: identifier).language.languageCode?.identifier
                ?? String(identifier.prefix(2))
            if let lang = Lang(rawValue: code) { return lang }
        }
        return .en
    }()
}

func tr(_ en: String, _ fr: String, _ es: String, _ de: String, _ ja: String) -> String {
    switch Lang.current {
    case .en: return en
    case .fr: return fr
    case .es: return es
    case .de: return de
    case .ja: return ja
    }
}

/// Every interface string.
enum S {
    static var ok: String { "OK" }
    static var cancel: String { tr("Cancel", "Annuler", "Cancelar", "Abbrechen", "キャンセル") }
    static var save: String { tr("Save", "Enregistrer", "Guardar", "Sichern", "保存") }
    static var settingsMenu: String { tr("Settings…", "Réglages…", "Ajustes…", "Einstellungen …", "設定…") }
    static var quit: String { tr("Quit Signet", "Quitter Signet", "Salir de Signet", "Signet beenden", "Signet を終了") }
    static var checkUpdates: String { tr("Check for Updates…", "Rechercher des mises à jour…", "Buscar actualizaciones…", "Nach Updates suchen …", "アップデートを確認…") }
    static var untitledThread: String { tr("Untitled work", "Travail sans titre", "Trabajo sin título", "Unbenannte Arbeit", "無題の作業") }
    static var lessThanAMinute: String { tr("under a minute", "moins d'une minute", "menos de un minuto", "unter einer Minute", "1分未満") }
    static var whereYouLeftOff: String { tr("Where you left off", "Là où tu t'étais arrêté", "Donde lo dejaste", "Wo du aufgehört hast", "中断したところ") }
    static var willReopen: String { tr("What will reopen", "Ce qui va se rouvrir", "Lo que se reabrirá", "Wird wieder geöffnet", "再び開くもの") }
    static var doneShowNext: String { tr("Done", "Terminé", "Hecho", "Fertig", "完了") }
    static var returnToWork: String { tr("Return to where you were", "Revenir là où j'étais", "Volver a donde estaba", "Dorthin zurück", "元の場所に戻る") }
    static var waitingOnYou: String { tr("Waiting on you", "T'attend", "Te espera", "Wartet auf dich", "あなた待ち") }
    static var badgeBlocked: String { tr("BLOCKED", "BLOQUÉ", "BLOQUEADO", "BLOCKIERT", "停止中") }
    static var badgeYourTurn: String { tr("YOUR TURN", "À TOI", "TU TURNO", "DU BIST DRAN", "あなたの番") }
    static var beforeYouStop: String { tr("Before you stop", "Avant de t'arrêter", "Antes de parar", "Bevor du aufhörst", "中断する前に") }
    static var notePlaceholder: String { tr("Where did you leave off? What's next?", "Où en étais-tu ? Et ensuite ?", "¿Dónde lo dejaste? ¿Qué sigue?", "Wo warst du? Was kommt als Nächstes?", "どこまで進んだ？次は何？") }
    static var noteHint: String { tr("Lines starting with “- ” become tasks.", "Les lignes qui commencent par « - » deviennent des tâches.", "Las líneas que empiezan por «- » se convierten en tareas.", "Zeilen mit „- “ werden zu Aufgaben.", "「- 」で始まる行はタスクになります。") }
    static var nowHeader: String { tr("Now", "En ce moment", "Ahora", "Gerade", "現在") }
    static var paused: String { tr("Paused: Signet isn't following your work", "En pause : Signet ne suit pas ton travail", "En pausa: Signet no sigue tu trabajo", "Pausiert: Signet verfolgt nichts", "一時停止中：記録していません") }
    static var justStarted: String { tr("Signet is following your work. Your first threads appear after a few minutes.", "Signet suit ton travail. Tes premiers fils apparaissent au bout de quelques minutes.", "Signet sigue tu trabajo. Los primeros hilos aparecen en unos minutos.", "Signet verfolgt deine Arbeit. Erste Fäden erscheinen nach ein paar Minuten.", "Signet が作業を記録中。数分後に最初のスレッドが表示されます。") }
    static var leaveNote: String { tr("Leave a note", "Laisser une note", "Dejar una nota", "Notiz hinterlassen", "メモを残す") }
    static var pause: String { tr("Pause", "Pause", "Pausar", "Pausieren", "一時停止") }
    static var resume: String { tr("Resume", "Reprendre", "Reanudar", "Fortsetzen", "再開") }
    static var searchHistory: String { tr("Search the last 7 days…", "Rechercher dans les 7 derniers jours…", "Buscar en los últimos 7 días…", "Letzte 7 Tage durchsuchen …", "過去 7 日間を検索…") }
    static var searchNothing: String { tr("Nothing found in the last 7 days.", "Rien trouvé dans les 7 derniers jours.", "Nada en los últimos 7 días.", "Nichts in den letzten 7 Tagen gefunden.", "過去 7 日間に見つかりません。") }
    static func reopen(_ app: String) -> String { tr("Reopen in \(app)", "Rouvrir dans \(app)", "Reabrir en \(app)", "In \(app) wieder öffnen", "\(app) で開き直す") }
    static var daySummaryMenu: String { tr("Day Summary", "Résumé de la journée", "Resumen del día", "Tagesübersicht", "1 日のまとめ") }
    static var daySummaryToggle: String { tr("Show it by itself at the end of the day", "L'afficher tout seul en fin de journée", "Mostrarlo solo al final del día", "Am Tagesende von selbst zeigen", "1 日の終わりに自動で表示") }
    static var daySummaryAt: String { tr("At", "À", "A las", "Um", "時刻") }
    static func daySummaryTitle(_ day: String) -> String { tr("Day of \(day)", "Journée du \(day)", "Día \(day)", "Tag: \(day)", "\(day) のまとめ") }
    static func dayTotal(_ d: String) -> String { tr("\(d) of work", "\(d) de travail", "\(d) de trabajo", "\(d) Arbeit", "作業 \(d)") }
    static var dayNothing: String { tr("Nothing followed today yet.", "Rien de suivi aujourd'hui pour l'instant.", "Nada registrado hoy todavía.", "Heute noch nichts erfasst.", "今日の記録はまだありません。") }
    static var copySummary: String { tr("Copy as Text", "Copier en texte", "Copiar como texto", "Als Text kopieren", "テキストでコピー") }
    static var copied: String { tr("Copied", "Copié", "Copiado", "Kopiert", "コピーしました") }
    static var close: String { tr("Close", "Fermer", "Cerrar", "Schließen", "閉じる") }
    static var todayHeader: String { tr("Today", "Aujourd'hui", "Hoy", "Heute", "今日") }
    static var addTask: String { tr("Add a task…", "Ajouter une tâche…", "Añadir una tarea…", "Aufgabe hinzufügen …", "タスクを追加…") }
    static var welcomeTitle: String { tr("Welcome to Signet", "Bienvenue dans Signet", "Te damos la bienvenida a Signet", "Willkommen bei Signet", "Signet へようこそ") }
    static var welcomeText: String { tr("Signet follows your work across apps and tabs on its own. After a break or a call, it shows where you left off and brings everything back in one click.\n\nPress ⌥⌘B to leave yourself a note before you get pulled away, ⌥⌘R to see where you left off.\n\nEverything stays on your Mac. Allow Accessibility so Signet can read window titles.", "Signet suit ton travail dans tes apps et tes onglets, tout seul. Après une pause ou un appel, il te montre où tu en étais et rouvre tout en un clic.\n\n⌥⌘B pour te laisser une note avant d'être interrompu, ⌥⌘R pour voir où tu en étais.\n\nTout reste sur ton Mac. Autorise l'accessibilité pour que Signet lise les titres des fenêtres.", "Signet sigue tu trabajo entre apps y pestañas. Tras una pausa o una llamada, te muestra dónde lo dejaste y lo reabre todo con un clic.\n\n⌥⌘B para dejarte una nota, ⌥⌘R para ver dónde lo dejaste.\n\nTodo se queda en tu Mac. Permite Accesibilidad para leer los títulos de ventana.", "Signet verfolgt deine Arbeit über Apps und Tabs. Nach einer Pause oder einem Anruf zeigt es, wo du warst, und öffnet alles mit einem Klick.\n\n⌥⌘B für eine Notiz, ⌥⌘R um zu sehen, wo du warst.\n\nAlles bleibt auf deinem Mac. Erlaube die Bedienungshilfen für Fenstertitel.", "Signet はアプリやタブでの作業を自動で記録し、休憩や通話の後に中断したところを示して一度で元に戻します。\n\n⌥⌘B で中断前にメモ、⌥⌘R で中断したところを表示。\n\nデータはすべて Mac に保存されます。ウインドウ名を読むためアクセシビリティを許可してください。") }
    static var allowAccessibility: String { tr("Allow Accessibility…", "Autoriser l'accessibilité…", "Permitir Accesibilidad…", "Bedienungshilfen erlauben …", "アクセシビリティを許可…") }
    static var notNow: String { tr("Not Now", "Plus tard", "Ahora no", "Nicht jetzt", "後で") }
    static var settingsTitle: String { tr("Signet Settings", "Réglages de Signet", "Ajustes de Signet", "Signet-Einstellungen", "Signet の設定") }
    static var launchAtLogin: String { tr("Open at login", "Ouvrir à l'ouverture de session", "Abrir al iniciar sesión", "Beim Anmelden öffnen", "ログイン時に開く") }
    static var smartReturnToggle: String { tr("Show where I left off when I come back", "Montrer où j'en étais à mon retour", "Mostrar dónde lo dejé al volver", "Beim Zurückkommen zeigen, wo ich war", "戻ったときに中断したところを表示") }
    static var followTabs: String { tr("Follow browser tabs (Safari, Chrome, Arc…)", "Suivre les onglets du navigateur (Safari, Chrome, Arc…)", "Seguir las pestañas del navegador", "Browser-Tabs verfolgen (Safari, Chrome, Arc …)", "ブラウザのタブを記録（Safari、Chrome、Arc…）") }
    static var showAgents: String { tr("Show Claude Code sessions waiting on me", "Afficher les sessions Claude Code qui m'attendent", "Mostrar sesiones de Claude Code que me esperan", "Wartende Claude-Code-Sitzungen zeigen", "待機中の Claude Code セッションを表示") }
    static var shortcutsHeader: String { tr("Keyboard shortcuts", "Raccourcis clavier", "Atajos de teclado", "Tastenkürzel", "キーボードショートカット") }
    static var shortcutsEnable: String { tr("Global shortcuts", "Raccourcis globaux", "Atajos globales", "Globale Kurzbefehle", "グローバルショートカット") }
    static var privacyHeader: String { tr("Privacy", "Confidentialité", "Privacidad", "Datenschutz", "プライバシー") }
    static var privacyText: String { tr("Your work history stays on this Mac (7 days), never sent anywhere. These apps are never recorded:", "Ton historique reste sur ce Mac (7 jours) et n'est envoyé nulle part. Ces apps ne sont jamais enregistrées :", "Tu historial se queda en este Mac (7 días). Estas apps nunca se registran:", "Dein Verlauf bleibt auf diesem Mac (7 Tage). Diese Apps werden nie erfasst:", "履歴はこの Mac に7日間だけ保存され、送信されません。次のアプリは記録しません：") }
    static var excludeApp: String { tr("Exclude an App…", "Exclure une app…", "Excluir una app…", "App ausschließen …", "アプリを除外…") }
    static var forgetHistory: String { tr("Forget My History", "Effacer mon historique", "Borrar mi historial", "Verlauf löschen", "履歴を消去") }
    static var forgetHistoryConfirm: String { tr("Forget every thread and note Signet has recorded?", "Effacer tous les fils et notes enregistrés par Signet ?", "¿Borrar todos los hilos y notas de Signet?", "Alle Fäden und Notizen von Signet löschen?", "Signet が記録したすべてを消去しますか？") }
    static var permissionsHeader: String { tr("Permissions", "Autorisations", "Permisos", "Berechtigungen", "アクセス権") }
    static var accessibility: String { tr("Accessibility", "Accessibilité", "Accesibilidad", "Bedienungshilfen", "アクセシビリティ") }
    static var accessibilityHelp: String { tr("To read window titles and open documents.", "Pour lire les titres des fenêtres et les documents ouverts.", "Para leer títulos de ventana y documentos abiertos.", "Für Fenstertitel und geöffnete Dokumente.", "ウインドウ名と開いている書類を読むため。") }
    static var granted: String { tr("Granted", "Accordée", "Concedido", "Erteilt", "許可済み") }
    static var autoUpdates: String { tr("Automatic updates", "Mises à jour automatiques", "Actualizaciones automáticas", "Automatische Updates", "自動アップデート") }
    static var sourceCode: String { tr("Source code on GitHub (MIT)", "Code source sur GitHub (MIT)", "Código fuente en GitHub (MIT)", "Quellcode auf GitHub (MIT)", "GitHub のソースコード（MIT）") }

    static func ago(_ d: String) -> String { tr("\(d) ago", "il y a \(d)", "hace \(d)", "vor \(d)", "\(d)前") }
    static func noteFor(_ t: String) -> String { tr("For: \(t)", "Pour : \(t)", "Para: \(t)", "Für: \(t)", "対象：\(t)") }
    static func awayAfter(_ m: Int) -> String { tr("Away after \(m) min without activity", "Absent après \(m) min sans activité", "Ausente tras \(m) min sin actividad", "Abwesend nach \(m) Min. ohne Aktivität", "\(m) 分操作がないと離席") }
    static func version(_ v: String) -> String { tr("Version \(v)", "Version \(v)", "Versión \(v)", "Version \(v)", "バージョン \(v)") }

    /// "45 min, mostly in Xcode and Safari (3 pages)."
    static func summary(_ duration: String, apps: [String], pages: Int) -> String {
        let list = apps.joined(separator: tr(" and ", " et ", " y ", " und ", "と"))
        let pagesText = pages > 0 ? tr(" (\(pages) pages)", " (\(pages) pages)", " (\(pages) páginas)", " (\(pages) Seiten)", "（\(pages) ページ）") : ""
        if apps.isEmpty { return duration }
        return tr("\(duration), mostly in \(list)\(pagesText).", "\(duration), surtout dans \(list)\(pagesText).",
                  "\(duration), sobre todo en \(list)\(pagesText).", "\(duration), vor allem in \(list)\(pagesText).",
                  "\(duration)、主に \(list)\(pagesText)。")
    }
}
