package com.chesslab

/**
 * Où en sont les fils qui exécutent du code de l'app, et ceux du répartiteur de coroutines.
 *
 * Un délai dépassé dit seulement « rien n'est venu » : pas si le toucher est parti dans le vide, si un travail de fond
 * tourne encore, ou s'il attend derrière autre chose. Les batteries complètes du 26/12/2026 sur le Galaxy ont eu
 * chacune UN délai dépassé, sur un test différent (import d'une collection, liste de la bibliothèque), jamais
 * rejoué seul : ce rapport, joint à l'échec par [LanguageRule], est là pour dire la prochaine fois ce qui tournait.
 */
object ThreadReport {
    fun now(): String {
        val others = Thread.getAllStackTraces().filterKeys { it != Thread.currentThread() }
        val workers = others.keys.filter { it.name.startsWith("DefaultDispatcher-worker") }.groupingBy { it.state }.eachCount()
        val busy = others.entries.filter { (_, stack) ->
            stack.any { it.className.startsWith("com.chesslab") || it.className.startsWith("chesskit") }
        }
        return "fils du répartiteur : $workers\n" + busy.joinToString("\n") { (thread, stack) ->
            "  [${thread.name}, ${thread.state}] " +
                stack.take(14).joinToString(" < ") { "${it.className.substringAfterLast('.')}.${it.methodName}:${it.lineNumber}" }
        }
    }
}
