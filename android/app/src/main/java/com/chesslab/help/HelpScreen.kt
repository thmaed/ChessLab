package com.chesslab.help

import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.Casino
import androidx.compose.material.icons.filled.Science
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material.icons.filled.Email
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Search
import androidx.compose.foundation.border
import androidx.compose.material3.Icon
import androidx.compose.foundation.clickable
import androidx.compose.ui.Alignment
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInRoot
import androidx.compose.runtime.mutableStateOf
import androidx.compose.material.icons.filled.CloudOff
import androidx.compose.material.icons.filled.Extension
import androidx.compose.material.icons.filled.Groups
import androidx.compose.material.icons.filled.MenuBook
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.PhotoCamera
import androidx.compose.material.icons.filled.Psychology
import androidx.compose.material.icons.filled.Shield
import androidx.compose.material.icons.filled.Speed
import androidx.compose.material.icons.filled.ShowChart
import androidx.compose.material.icons.filled.TrendingUp
import androidx.compose.material.icons.filled.LocalFireDepartment
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.filled.ExpandLess
import androidx.compose.material.icons.filled.ExpandMore
import androidx.compose.runtime.getValue
import androidx.compose.runtime.setValue
import com.chesslab.ui.CardShape
import com.chesslab.ui.IconBadge
import com.chesslab.ui.cardGradient
import com.chesslab.ui.subtleBorder
import com.chesslab.ui.Palette
import androidx.compose.ui.res.stringResource
import com.chesslab.R

/**
 * L'aide. Pendant réduit de `HelpView.swift`.
 *
 * On y dit ce que l'app FAIT VRAIMENT, y compris quand c'est moins flatteur :
 * ce que le filet corrige, ce que le scanner ne devine pas, ce que les niveaux
 * signifient. Une aide qui ne dit que le bon côté ne sert à personne.
 */
@Composable
fun HelpScreen(
    onReplayTour: () -> Unit = {},
    onReplayWhatsNew: () -> Unit = {},
    onOpen: (HelpDestination) -> Unit = {},
    /** La rubrique à ouvrir d'emblée, et vers laquelle défiler (« guess » depuis la petite aide du module). */
    focus: String? = null,
    /** Ouverte DEPUIS un module : seulement les rubriques — ni visite, ni FAQ, ni contact. Pendant iOS. */
    embedded: Boolean = false,
) {
    val scroll = rememberScrollState()
    var openId by androidx.compose.runtime.saveable.rememberSaveable { androidx.compose.runtime.mutableStateOf(focus) }
    // Défiler jusqu'à la rubrique demandée : sa position dans le CONTENU = sa position à l'écran − le haut de la
    // fenêtre de défilement + ce qui a déjà défilé.
    var viewportTop by androidx.compose.runtime.remember { mutableStateOf(0f) }
    var focusY by androidx.compose.runtime.remember { mutableStateOf<Int?>(null) }
    androidx.compose.runtime.LaunchedEffect(focusY) { focusY?.let { scroll.scrollTo(it) } }
    // La recherche (31/12/2026, pendant de `HelpView.query`) : ne garde que les questions et les rubriques qui
    // portent les mots tapés. La visite, le contact et les remerciements s'effacent, ils ne sont pas ce qu'on
    // cherche. Ouverte depuis un module, pas de recherche : l'Aide n'y montre qu'une rubrique.
    var query by androidx.compose.runtime.saveable.rememberSaveable { mutableStateOf("") }
    val searching = !embedded && HelpSearch.isActive(query)
    val shownFaqs = if (!searching) faqs else faqs.filter {
        HelpSearch.matches(query, listOf(stringResource(it.question), stringResource(it.answer)))
    }
    val shownEntries = if (!searching) entries else entries.filter {
        HelpSearch.matches(query, listOf(stringResource(it.title), stringResource(it.summary), stringResource(it.body)))
    }
    androidx.compose.runtime.LaunchedEffect(query) { if (searching) scroll.scrollTo(0) }
  Column(Modifier.fillMaxSize()) {
    // Le champ reste EN HAUT, hors du défilement : on affine la saisie en regardant les résultats.
    if (!embedded) HelpSearchBar(query) { query = it }
    Column(
        Modifier.weight(1f).fillMaxWidth().onGloballyPositioned { viewportTop = it.positionInRoot().y }
            .verticalScroll(scroll).padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
      if (!embedded && !searching) {
        // EN TÊTE, pas au fond : celui qui ouvre l'Aide pour retrouver la
        // visite ne doit pas la chercher sous neuf modules.
        Row(
            Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(14.dp))
                .background(Palette.surface)
                .clickable(onClick = onReplayTour)
                .padding(14.dp)
                .testTag("revoir-visite"),
            horizontalArrangement = Arrangement.spacedBy(14.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            IconBadge(Icons.Default.AutoAwesome, Palette.accent, 42.dp)
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(
                    stringResource(R.string.discovery_replay_title), fontSize = 14.sp,
                    fontWeight = FontWeight.SemiBold, color = Palette.textPrimary,
                )
                Text(stringResource(R.string.discovery_replay_sub), fontSize = 12.sp, color = Palette.textSecondary)
            }
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = Palette.textTertiary, modifier = Modifier.size(16.dp))
        }
        Row(
            Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(14.dp))
                .background(Palette.surface)
                .clickable(onClick = onReplayWhatsNew)
                .padding(14.dp)
                .testTag("revoir-nouveautes"),
            horizontalArrangement = Arrangement.spacedBy(14.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            IconBadge(Icons.Default.Star, Palette.violet, 42.dp)
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(
                    stringResource(R.string.discovery_replay_news_title), fontSize = 14.sp,
                    fontWeight = FontWeight.SemiBold, color = Palette.textPrimary,
                )
                Text(stringResource(R.string.discovery_replay_news_sub), fontSize = 12.sp, color = Palette.textSecondary)
            }
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = Palette.textTertiary, modifier = Modifier.size(16.dp))
        }
      }
      if (!embedded && shownFaqs.isNotEmpty()) FaqSection(shownFaqs, onOpen)
        val onToggle: (String) -> Unit = { id -> openId = if (openId == id) null else id }
        val onPlaced: (String, Float) -> Unit = { id, rootY ->
            if (id == focus && focusY == null) focusY = (rootY - viewportTop + scroll.value).toInt()
        }
        shownEntries.filter { it.group == null }.forEach {
            EntryCard(it, subline(it, query, searching), openId == it.id, onToggle, onPlaced)
        }
        HelpGroup.entries.forEach { group ->
            val inGroup = shownEntries.filter { it.group == group }
            // Un groupe sans rubrique qui réponde ne garde pas son intertitre tout seul.
            if (inGroup.isNotEmpty()) Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(
                    stringResource(group.title).uppercase(), fontSize = 12.sp, fontWeight = FontWeight.Black,
                    letterSpacing = 1.1.sp, color = Palette.textTertiary, modifier = Modifier.padding(top = 8.dp),
                )
                inGroup.forEach { EntryCard(it, subline(it, query, searching), openId == it.id, onToggle, onPlaced) }
            }
        }
        // Rien ne répond : on le dit, plutôt qu'un écran vide.
        if (searching && shownFaqs.isEmpty() && shownEntries.isEmpty()) {
            com.chesslab.ui.EmptyStateBlock(
                Icons.Default.Search, stringResource(R.string.help_no_results_title),
                stringResource(R.string.help_no_results_body),
                Modifier.padding(top = 40.dp).testTag("aide-aucun-resultat"),
            )
        }
        if (!embedded && !searching) {
            ContactCard()
            InfoCard(
                Icons.Default.Favorite, Palette.rose,
                R.string.help_thanks_title, R.string.help_thanks_body,
            )
        }
        Spacer(Modifier.height(12.dp))
    }
  }
}

/**
 * Le champ de recherche de l'Aide, dessiné comme celui des listes de cours. Pendant du `.searchable` de `HelpView`.
 */
@Composable
private fun HelpSearchBar(query: String, onChange: (String) -> Unit) {
    Row(
        Modifier
            .padding(start = 20.dp, end = 20.dp, top = 12.dp)
            .fillMaxWidth()
            .clip(androidx.compose.foundation.shape.CircleShape)
            .background(Palette.surfaceElevated.copy(alpha = 0.96f))
            .border(1.dp, Palette.strokeStrong, androidx.compose.foundation.shape.CircleShape)
            .padding(start = 16.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(Icons.Default.Search, null, tint = Palette.textTertiary, modifier = Modifier.size(18.dp))
        Spacer(Modifier.width(10.dp))
        com.chesslab.ui.BasicTextFieldWithPlaceholder(
            query, stringResource(R.string.help_search), Modifier.weight(1f), tag = "aide-recherche", onChange = onChange,
        )
        // La croix ne s'affiche que s'il y a de quoi effacer ; sa place reste, le champ ne change pas de largeur.
        Box(Modifier.size(48.dp), contentAlignment = Alignment.Center) {
            if (query.isNotEmpty()) {
                androidx.compose.material3.IconButton(onClick = { onChange("") }, modifier = Modifier.testTag("aide-recherche-effacer")) {
                    Icon(
                        Icons.Default.Close, stringResource(R.string.guess_clear),
                        tint = Palette.textTertiary, modifier = Modifier.size(18.dp),
                    )
                }
            }
        }
    }
}

/**
 * Sous le titre d'une rubrique : son résumé — ou, pendant une recherche dont le mot n'est QUE dans le corps,
 * l'extrait qui le porte : sans lui, on ne verrait pas pourquoi la rubrique répond. Pendant de `HelpView.subline`.
 */
@Composable
private fun subline(entry: HelpEntry, query: String, searching: Boolean): String {
    val summary = stringResource(entry.summary)
    if (!searching || HelpSearch.matches(query, listOf(stringResource(entry.title), summary))) return summary
    return HelpSearch.excerpt(query, stringResource(entry.body)) ?: summary
}

/** Les groupes de l'Aide (29/11/2026). Pendant de `HelpView.Group`. */
private enum class HelpGroup(val title: Int) {
    play(R.string.help_group_play), train(R.string.help_group_train),
    analyze(R.string.help_group_analyze), yours(R.string.help_group_data),
}

/**
 * Une rubrique : REPLIÉE (icône, titre, une phrase), dépliée d'un toucher ; `id` sert au focus et au testTag
 * (« aide-guess »). Le texte est découpé en intertitres par [HelpText].
 */
private data class HelpEntry(
    val id: String,
    val group: HelpGroup?,
    val title: Int,
    val summary: Int,
    val body: Int,
    val icon: androidx.compose.ui.graphics.vector.ImageVector,
    val tint: androidx.compose.ui.graphics.Color,
    val showsGuessScoring: Boolean = false,
)

@Composable
private fun EntryCard(
    entry: HelpEntry, subline: String, isOpen: Boolean, onToggle: (String) -> Unit, onPlaced: (String, Float) -> Unit,
) {
    Column(
        Modifier
            .fillMaxWidth()
            .onGloballyPositioned { onPlaced(entry.id, it.positionInRoot().y) }
            .clip(CardShape)
            .background(cardGradient)
            .subtleBorder()
            .padding(14.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Row(
            Modifier.fillMaxWidth().clickable { onToggle(entry.id) }.testTag("aide-${entry.id}"),
            horizontalArrangement = Arrangement.spacedBy(12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            IconBadge(entry.icon, entry.tint, 36.dp)
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(stringResource(entry.title), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary)
                Text(subline, fontSize = 12.sp, color = Palette.textSecondary)
            }
            Icon(
                if (isOpen) Icons.Default.ExpandLess else Icons.Default.ExpandMore, null,
                tint = Palette.textTertiary, modifier = Modifier.size(18.dp),
            )
        }
        if (isOpen) {
            HelpTextView(stringResource(entry.body))
            if (entry.showsGuessScoring) com.chesslab.ui.GuessScoringTable()
        }
    }
}

/**
 * Le texte d'une rubrique, découpé (29/11/2026) : un paragraphe dont la première ligne est en CAPITALES devient un
 * intertitre. Pendant de `HelpText` (iOS), même règle et mêmes cas de test.
 */
object HelpText {
    data class Section(val heading: String?, val body: String)

    fun sections(text: String): List<Section> = text.split("\n\n").mapNotNull { paragraph ->
        val lines = paragraph.split("\n")
        val first = lines.first().trim()
        if (first.isEmpty()) return@mapNotNull null
        val isHeading = lines.size > 1 && first.length <= 60 && first == first.uppercase() && first.any { it.isLetter() }
        if (isHeading) Section(first, lines.drop(1).joinToString("\n")) else Section(null, paragraph)
    }
}

@Composable
private fun HelpTextView(text: String) {
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        HelpText.sections(text).forEach { section ->
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                section.heading?.let {
                    Text(it, fontSize = 12.sp, fontWeight = FontWeight.Black, letterSpacing = 0.8.sp, color = Palette.accent)
                }
                Text(section.body, fontSize = 13.sp, lineHeight = 18.sp, color = Palette.textSecondary)
            }
        }
    }
}

/** Adresse de contact — la même que l'Aide iOS. */
private const val CONTACT_EMAIL = "tm@maeder.com"

/**
 * « Contactez le développeur ». Pendant de `contactCard` (HelpView.swift) :
 * un lien `mailto:` ouvre l'application de messagerie du téléphone, sans
 * aucune permission — la promesse « INTERNET seulement pour l'import en ligne » reste intacte. Sous le
 * texte, la photo de l'auteur, comme iOS : 60 % de la largeur de la FENÊTRE (pas
 * de l'écran : en multi-fenêtre, l'image sortirait du cadre), alignée sous le
 * même retrait que le titre.
 */
@Composable
private fun ContactCard() {
    val context = androidx.compose.ui.platform.LocalContext.current
    val missing = stringResource(R.string.help_contact_mail_missing, CONTACT_EMAIL)
    val windowWidth = androidx.compose.ui.platform.LocalConfiguration.current.screenWidthDp
    Column(
        Modifier
            .fillMaxWidth()
            .clip(CardShape)
            .background(cardGradient)
            .subtleBorder()
            .padding(14.dp)
            .testTag("aide-contact"),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            IconBadge(Icons.Default.Email, Palette.accent, 36.dp)
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(
                    stringResource(R.string.help_contact_title), fontSize = 14.sp,
                    fontWeight = FontWeight.Bold, color = Palette.textPrimary,
                )
                Text(stringResource(R.string.help_contact_body), fontSize = 12.sp, color = Palette.textSecondary)
                Text(
                    CONTACT_EMAIL, fontSize = 13.sp, fontWeight = FontWeight.Medium, color = Palette.accent,
                    modifier = Modifier
                        .clickable {
                            val mail = android.content.Intent(
                                android.content.Intent.ACTION_SENDTO, android.net.Uri.parse("mailto:$CONTACT_EMAIL"),
                            )
                            try {
                                context.startActivity(mail)
                            } catch (_: android.content.ActivityNotFoundException) {
                                android.widget.Toast.makeText(context, missing, android.widget.Toast.LENGTH_LONG).show()
                            }
                        }
                        .padding(vertical = 4.dp)
                        .testTag("aide-contact-mail"),
                )
            }
        }
        Row {
            // Le retrait de la colonne d'icône (36 dp) et de son espacement (12 dp).
            Spacer(Modifier.width(48.dp))
            androidx.compose.foundation.Image(
                painter = androidx.compose.ui.res.painterResource(R.drawable.author),
                contentDescription = null,
                contentScale = androidx.compose.ui.layout.ContentScale.Fit,
                modifier = Modifier
                    .width((windowWidth * 0.6f).dp)
                    .clip(RoundedCornerShape(12.dp))
                    .testTag("aide-auteur"),
            )
        }
    }
}

/** Une carte de texte simple : icône, titre, corps. */
@Composable
private fun InfoCard(
    icon: androidx.compose.ui.graphics.vector.ImageVector, tint: androidx.compose.ui.graphics.Color,
    title: Int, body: Int,
) {
    Row(
        Modifier
            .fillMaxWidth()
            .clip(CardShape)
            .background(cardGradient)
            .subtleBorder()
            .padding(14.dp),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        IconBadge(icon, tint, 36.dp)
        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text(
                stringResource(title), fontSize = 14.sp,
                fontWeight = FontWeight.Bold, color = Palette.textPrimary,
            )
            Text(stringResource(body), fontSize = 12.sp, color = Palette.textSecondary)
        }
    }
}

/** Les écrans qu'une réponse de la FAQ sait ouvrir. Pendant de `HelpView.Destination`. */
enum class HelpDestination { analysis, positionEditor, puzzles, settings }

/**
 * Une question PRATIQUE et sa réponse. Pendant de `HelpView.Question` (iOS) : nées des
 * retours d'utilisateurs (28/10/2026) — les fonctions existaient, l'Aide les décrivait
 * par module, et personne ne les trouvait par la tâche.
 */
private data class Faq(
    val id: String,
    val question: Int,
    val answer: Int,
    val action: Pair<Int, HelpDestination>? = null,
)

private val faqs = listOf(
    Faq("takeback", R.string.faq_takeback_q, R.string.faq_takeback_a),
    Faq("variation", R.string.faq_variation_q, R.string.faq_variation_a, R.string.faq_open_analysis to HelpDestination.analysis),
    Faq("position", R.string.faq_position_q, R.string.faq_position_a, R.string.faq_open_editor to HelpDestination.positionEditor),
    Faq("missed", R.string.faq_missed_q, R.string.faq_missed_a, R.string.faq_open_puzzles to HelpDestination.puzzles),
    Faq("version", R.string.faq_version_q, R.string.faq_version_a, R.string.faq_open_settings to HelpDestination.settings),
)

/** Questions fréquentes : une ligne par question, la réponse se déplie au toucher. */
@Composable
private fun FaqSection(shown: List<Faq>, onOpen: (HelpDestination) -> Unit) {
    var openId by androidx.compose.runtime.saveable.rememberSaveable { androidx.compose.runtime.mutableStateOf<String?>(null) }
    Column(
        Modifier
            .fillMaxWidth()
            .clip(CardShape)
            .background(cardGradient)
            .subtleBorder()
            .padding(horizontal = 14.dp, vertical = 12.dp),
    ) {
        Text(
            stringResource(R.string.faq_title), fontSize = 15.sp,
            fontWeight = FontWeight.Bold, color = Palette.textPrimary,
            modifier = Modifier.padding(bottom = 6.dp),
        )
        shown.forEachIndexed { index, faq ->
            if (index > 0) androidx.compose.material3.HorizontalDivider(color = Palette.stroke)
            val isOpen = openId == faq.id
            Row(
                Modifier
                    .fillMaxWidth()
                    .clickable { openId = if (isOpen) null else faq.id }
                    .padding(vertical = 10.dp)
                    .testTag("faq-${faq.id}"),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    stringResource(faq.question), fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
                    color = Palette.textPrimary, modifier = Modifier.weight(1f),
                )
                Icon(
                    if (isOpen) Icons.Default.ExpandLess else Icons.Default.ExpandMore, null,
                    tint = Palette.textTertiary, modifier = Modifier.size(18.dp),
                )
            }
            if (isOpen) {
                Text(stringResource(faq.answer), fontSize = 13.sp, color = Palette.textSecondary)
                faq.action?.let { (label, destination) ->
                    Text(
                        stringResource(label) + " →", fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
                        color = Palette.accent,
                        modifier = Modifier
                            .padding(top = 8.dp, bottom = 10.dp)
                            .clickable { onOpen(destination) }
                            .testTag("faq-${faq.id}-ouvrir"),
                    )
                } ?: Spacer(Modifier.height(10.dp))
            }
        }
    }
}

/**
 * Les rubriques, groupées comme sur iOS (29/11/2026). Le contenu reste celui d'Android, plus court et découpé
 * autrement (écart de contenu assumé, voir PARITE.md) ; la présentation, elle, est la même. Les nouveautés des
 * versions précédentes ne restent pas dans l'Aide : « Revoir les nouveautés » montre celles de la version en cours.
 */
private val entries = listOf(
    HelpEntry("news", null, R.string.help_news29_title, R.string.help_summary_news, R.string.help_news29_body, Icons.Default.AutoAwesome, Palette.accent),
    HelpEntry("characters", HelpGroup.play, R.string.help_characters_title, R.string.help_summary_characters, R.string.help_characters_body, Icons.Default.Groups, Palette.accent),
    HelpEntry("level", HelpGroup.play, R.string.help_level_title, R.string.help_summary_level, R.string.help_level_body, Icons.Default.Speed, Palette.info),
    HelpEntry("safety", HelpGroup.play, R.string.help_safety_title, R.string.help_summary_safety, R.string.help_safety_body, Icons.Default.Shield, Palette.teal),
    HelpEntry("voice", HelpGroup.play, R.string.help_voice_title, R.string.help_summary_voice, R.string.help_voice_body, Icons.Default.Mic, Palette.accent),
    HelpEntry("variants", HelpGroup.play, R.string.help_variants_title, R.string.help_summary_variants, R.string.help_variants_body, Icons.Default.Casino, Palette.accent),
    HelpEntry("daily", HelpGroup.train, R.string.help_daily_title, R.string.help_summary_daily, R.string.help_daily_body, Icons.Default.LocalFireDepartment, Palette.warning),
    HelpEntry("puzzles", HelpGroup.train, R.string.help_puzzles_title, R.string.help_summary_puzzles, R.string.help_puzzles_body, Icons.Default.Extension, Palette.violet),
    HelpEntry("rating", HelpGroup.train, R.string.help_rating_title, R.string.help_summary_rating, R.string.help_rating_body, Icons.Default.TrendingUp, Palette.violet),
    HelpEntry("courses", HelpGroup.train, R.string.help_courses_title, R.string.help_summary_courses, R.string.help_courses_body, Icons.Default.MenuBook, Palette.info),
    HelpEntry("training", HelpGroup.train, R.string.help_training_title, R.string.help_summary_training, R.string.help_training_body, Icons.Default.Psychology, Palette.gold),
    HelpEntry("visualization", HelpGroup.train, R.string.help_visualization_title, R.string.help_summary_visualization, R.string.help_visualization_body, Icons.Default.Visibility, Palette.teal),
    HelpEntry("guess", HelpGroup.train, R.string.guess_title, R.string.help_summary_guess, R.string.help_guess_body, com.chesslab.ui.MasterstrokeIcon, Palette.gold, showsGuessScoring = true),
    HelpEntry("analysis", HelpGroup.analyze, R.string.help_analysis_title, R.string.help_summary_analysis, R.string.help_analysis_body, Icons.Default.ShowChart, Palette.warning),
    HelpEntry("lab", HelpGroup.analyze, R.string.help_lab_title, R.string.help_summary_lab, R.string.help_lab_body, Icons.Default.Science, Palette.violet),
    HelpEntry("scanner", HelpGroup.analyze, R.string.help_scanner_title, R.string.help_summary_scanner, R.string.help_scanner_body, Icons.Default.PhotoCamera, Palette.accentSecondary),
    HelpEntry("offline", HelpGroup.yours, R.string.help_offline_title, R.string.help_summary_offline, R.string.help_offline_body, Icons.Default.CloudOff, Palette.textSecondary),
)
