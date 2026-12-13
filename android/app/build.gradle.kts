import java.util.Properties
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.plugin.compose")
    id("com.google.devtools.ksp")
    id("com.github.triplet.play")
}

// Les réseaux NNUE vivent déjà dans ChessLab/Resources/ : recopiés dans les
// assets au build plutôt que dupliqués dans Git (75 Mo).
val generatedAssets = layout.buildDirectory.dir("generatedAssets")
val copyAssets by tasks.registering(Copy::class) {
    from(rootProject.file("../ChessLab/Resources")) {
        include("nn-*.nnue")
        include("lichess_puzzles.json")
        include("openings/**")          // cours d'ouvertures ET de finales
        include("openings_stats/**")    // le sidecar Labs : maîtres et moteur par position
        include("opponent_books.json")  // les répertoires des personnages
        include("opening_book.json")    // le livre d'ouvertures général
        include("opening_library.json") // les lignes qui étendent la théorie de l'analyse
        include("master_games.pgn")     // le recueil de « Devinez le coup » (tools/master-games)
        include("master_portraits/**")  // ses portraits dessinés des maîtres (tools/master-portraits)
        include("master_engine.tsv")    // son précalcul Stockfish (tools/master-games/precompute_engine.py)
    }
    // le modèle vit dans tools/, avec le script qui le produit
    from(rootProject.file("../tools/maia3-spike")) { include("maia3_23m_fp16.onnx") }
    from(rootProject.file("../tools/yolo-spike")) { include("chess_pieces_yolo.onnx") }
    into(generatedAssets)
    // `Copy` n'efface rien : un réseau d'une ancienne version de Stockfish resterait
    // dans l'APK (75 Mo pour rien) après un changement de moteur.
    doFirst { delete(fileTree(generatedAssets) { include("nn-*.nnue") }) }
}

/**
 * Les NOMS des cours, traduits — extraits du catalogue de localisation iOS.
 *
 * Le nom d'un cours (« Italian Game », « The Opposition ») est une chaîne
 * UNIQUE dans `opening_catalog.json` : côté iOS il sert de CLÉ de traduction
 * (`Bundle.main.localizedString(forKey: entry.name…)`), et l'app en français
 * affiche donc « Partie italienne ». Android lisait le nom brut, et montrait
 * cent trente-six titres en anglais dans une app en français.
 *
 * Le fichier est GÉNÉRÉ au build depuis `Localizable.xcstrings` plutôt que
 * recopié dans Git : une traduction changée côté iOS ne doit pas avoir à être
 * reportée à la main, sous peine de divergence silencieuse.
 */
val generateCourseNames by tasks.registering {
    val catalog = rootProject.file("../ChessLab/Resources/openings/opening_catalog.json")
    val strings = rootProject.file("../ChessLab/Localizable.xcstrings")
    val output = generatedAssets.map { it.file("openings/course_names.json") }
    inputs.file(catalog)
    inputs.file(strings)
    outputs.file(output)
    doLast {
        @Suppress("UNCHECKED_CAST")
        fun parse(text: String): Any? = groovy.json.JsonSlurper().parseText(text)
        val names = (parse(catalog.readText()) as List<Map<String, Any?>>)
            .mapNotNull { it["name"] as? String }
            .toSortedSet()
        val table = (parse(strings.readText()) as Map<String, Any?>)["strings"] as Map<String, Any?>
        val out = LinkedHashMap<String, Map<String, String>>()
        for (name in names) {
            val entry = table[name] as? Map<String, Any?> ?: continue
            val localizations = entry["localizations"] as? Map<String, Any?> ?: continue
            val byLanguage = LinkedHashMap<String, String>()
            for (language in listOf("fr", "en", "es", "de", "it", "pt", "pt-PT", "ar")) {
                val unit = (localizations[language] as? Map<String, Any?>)
                    ?.get("stringUnit") as? Map<String, Any?> ?: continue
                (unit["value"] as? String)?.let { byLanguage[language] = it }
            }
            if (byLanguage.isNotEmpty()) out[name] = byLanguage
        }
        val file = output.get().asFile
        file.parentFile.mkdirs()
        file.writeText(groovy.json.JsonOutput.toJson(out))
        logger.lifecycle("course_names.json : " + out.size + " noms traduits sur " + names.size)
    }
}

// La signature de publication. Le trousseau ne vit PAS dans le dépôt : le
// fichier de propriétés est cherché dans ~/.chesslab-android/, puis dans
// android/keystore.properties (lui aussi ignoré par Git). Sans lui, le build
// release marche quand même — il sort simplement non signé, bon pour un essai
// local mais pas pour Google Play.
val keystoreProps = Properties().apply {
    listOf(
        File(System.getProperty("user.home"), ".chesslab-android/keystore.properties"),
        rootProject.file("keystore.properties"),
    ).firstOrNull { it.exists() }?.inputStream()?.use { load(it) }
}

// La clé du compte de service Google Play. Comme le trousseau de signature,
// elle ne vit PAS dans le dépôt : on la cherche dans ~/.private_keys/ — là où
// vit déjà la clé App Store Connect — puis dans android/, lui aussi ignoré.
val playCredentials = listOf(
    File(System.getProperty("user.home"), ".private_keys/play-service-account.json"),
    rootProject.file("play-service-account.json"),
).firstOrNull { it.exists() }

play {
    // Sans clé, le greffon se tait : `./gradlew build` marche pour qui n'a pas
    // à publier, et les tâches de publication disent pourquoi elles ne font
    // rien plutôt que d'échouer en énumérant des chemins.
    enabled.set(playCredentials != null)
    playCredentials?.let { serviceAccountCredentials.set(it) }

    // Un AAB, jamais un APK : Google Play n'accepte plus d'APK pour une app neuve.
    defaultToAppBundles.set(true)

    // On ne vise JAMAIS la production par défaut. Publier se demande
    // explicitement (`--track production`), et l'accès à la production
    // n'est de toute façon accordé qu'après le test fermé de 14 jours.
    track.set("internal")
    releaseStatus.set(com.github.triplet.gradle.androidpublisher.ReleaseStatus.COMPLETED)

}

/**
 * Le numéro de version de la PROCHAINE release, tenu dans `version.properties`.
 *
 * Il ne se saisit plus à la main : la tâche `bumpVersionCode` l'incrémente
 * après chaque `assembleRelease` / `bundleRelease`. Une construction produit
 * donc toujours un numéro que Google n'a jamais vu, et l'erreur « Le code de
 * version N a déjà été utilisé » ne peut plus se produire.
 */
val fichierVersion = file("../version.properties")
val prochainVersionCode: Int = Properties().apply {
    fichierVersion.inputStream().use { load(it) }
}.getProperty("versionCode").trim().toInt()

android {
    // Le `namespace` est le paquet KOTLIN — celui des fichiers source et de la
    // classe `R`. Il n'a pas à ressembler à l'identifiant du Play Store, et le
    // renommer ferait bouger des milliers de lignes pour rien.
    namespace = "com.chesslab"
    // Le NDK est déclaré ICI aussi, et pas seulement dans `engine` qui compile
    // les moteurs : sans lui, AGP ne trouve pas `llvm-strip` au moment
    // d'empaqueter et renonce en une ligne noyée dans le journal — « Unable to
    // strip the following libraries, packaging them as they are ». Les
    // bibliothèques partaient donc chez les utilisateurs avec leurs
    // informations de débogage : 20 Mo pour rien.
    ndkVersion = "27.2.12479018"
    // 36 = Android 16. Google exige que toute NOUVELLE app vise au moins ce
    // niveau ; la console refuse le fichier sinon, et c'est une erreur, pas un
    // avertissement.
    compileSdk = 37

    defaultConfig {
        // L'identifiant sous lequel Google Play connaît l'app, et sous lequel
        // Android la distingue de toute autre. Il est DÉFINITIF une fois la
        // première version envoyée : ni Google ni Android ne savent renommer
        // une app installée. C'est aussi celui qui était déjà enregistré dans
        // la console, et le bon des deux — `com.chesslab` laisserait entendre
        // qu'on possède le domaine chesslab.com.
        applicationId = "com.maeder.chesslab"
        minSdk = 26
        targetSdk = 36
        // Lu dans `version.properties`, et incrémenté TOUT SEUL après chaque
        // construction de release. Google consomme un versionCode dès qu'un
        // fichier est déposé — même refusé —, et le numéro 1 puis le 2 sont
        // partis ainsi, chacun coûtant un aller-retour.
        versionCode = prochainVersionCode
        // Celui-ci reste à la main : c'est ce que les gens LISENT.
        versionName = "2.7.1"
        ndk { abiFilters += listOf("arm64-v8a") }
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    sourceSets["main"].assets.srcDir(generatedAssets.get().asFile)

    signingConfigs {
        if (keystoreProps.getProperty("storeFile") != null) {
            create("release") {
                storeFile = file(keystoreProps.getProperty("storeFile"))
                storePassword = keystoreProps.getProperty("storePassword")
                keyAlias = keystoreProps.getProperty("keyAlias")
                keyPassword = keystoreProps.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // R8 reste DÉSACTIVÉ : les ponts JNI et les modèles ONNX se
            // chargent par réflexion et par nom, et un obfuscateur mal réglé
            // les casse en silence — un plantage qui n'apparaîtrait qu'en
            // production. À rallumer un jour, avec des règles écrites et une
            // suite de tests passée sur le build release.
            isMinifyEnabled = false
            signingConfig = signingConfigs.findByName("release")

            // Les SYMBOLES des bibliothèques natives, joints au bundle plutôt
            // que livrés DANS l'app.
            //
            // Sans eux, un plantage natif remonte en adresses nues, et l'outil
            // rattache chacune au symbole exporté le plus proche — ce qui
            // désigne régulièrement la mauvaise fonction. C'est exactement ce
            // qui est arrivé au plantage du 15/09 : la trace accusait
            // l'évaluation NNUE, la faute était ailleurs, et il a fallu la
            // décoder à la main.
            //
            // `SYMBOL_TABLE` et non `FULL` : les noms de fonctions suffisent à
            // lire une pile, tandis que les informations de débogage complètes
            // pèsent des dizaines de mégaoctets pour deux moteurs d'échecs.
            ndk { debugSymbolLevel = "SYMBOL_TABLE" }
        }
        debug {
            // Un identifiant DISTINCT, pour que le build de test et le build
            // signé cohabitent sur le même téléphone.
            //
            // Sans lui, installer l'un chasse l'autre — les signatures
            // diffèrent, Android refuse la mise à jour — et la seule issue est
            // de DÉSINSTALLER, ce qui emporte la bibliothèque de parties et
            // toute la progression. Vérifier une capture sur le build signé
            // puis relancer la suite instrumentée devenait un choix entre les
            // deux. Chacun a désormais son bac à sable.
            applicationIdSuffix = ".debug"
        }
    }

    /**
     * Le bundle ne se découpe PAS par langue.
     *
     * Par défaut, Google Play ne livre à chaque appareil que les ressources de
     * SA langue. Or l'app propose de changer de langue dans ses réglages : sur
     * un téléphone anglais, basculer en français ne trouvait rien à afficher et
     * ne faisait donc rien — un réglage qui semble marcher et n'agit pas. Rien
     * de tout cela ne se voit en installant un APK à la main, qui contient tout.
     *
     * Le remède habituel — télécharger la langue manquante avec Play Core —
     * nous est INTERDIT : le réseau n'a qu'une raison d'être dans l'app (l'import
     * en ligne des parties, à la demande), et c'est toute sa promesse. Il ne reste que celui-ci, et il ne coûte rien : deux langues
     * de chaînes pour tout le monde, quelques dizaines de kilo-octets sur 139 Mo.
     */
    bundle {
        language { enableSplit = false }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures { compose = true }
}

kotlin { compilerOptions { jvmTarget.set(JvmTarget.JVM_17) } }

// Les images de fixtures du scanner, déjà mises au format d'entrée par
// tools/yolo-spike, servent au test de bout en bout du scanner.
val testAssets = layout.buildDirectory.dir("testAssets")
val copyTestAssets by tasks.registering(Sync::class) {
    from(rootProject.file("../ChessLabTests/ScannerFixtures")) { include("*.png", "*.jpg", "manifest.json") }
    into(testAssets)
}
android.sourceSets["androidTest"].assets.srcDir(testAssets.get().asFile)

tasks.named("preBuild") { dependsOn(copyAssets, copyTestAssets, generateCourseNames) }

dependencies {
    implementation(project(":chesskit"))
    implementation(project(":engine"))
    implementation(project(":maia"))
    implementation(project(":vision"))

    implementation(platform("androidx.compose:compose-bom:2026.09.00"))
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
    implementation("androidx.activity:activity-compose:1.13.0")
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.11.0")
    implementation("androidx.lifecycle:lifecycle-runtime-compose:2.11.0")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.11.0")
    implementation("androidx.datastore:datastore-preferences:1.3.0")
    implementation("androidx.room:room-runtime:2.8.5")
    implementation("androidx.room:room-ktx:2.8.5")
    ksp("androidx.room:room-compiler:2.8.5")

    // Les tests JVM : FSRS et les files de révision sont du calcul pur, ils
    // n'ont rien à faire dans un émulateur.
    testImplementation("junit:junit:4.13.2")
    // `org.json` n'est qu'un TALON dans les tests JVM : chaque appel lève
    // « not mocked ». La vraie implémentation, elle, se comporte comme celle
    // d'Android — c'est ce qui permet de tester le format de transfert sans
    // émulateur.
    testImplementation("org.json:json:20240303")

    androidTestImplementation(platform("androidx.compose:compose-bom:2026.09.00"))
    androidTestImplementation("androidx.compose.ui:ui-test-junit4")
    androidTestImplementation("androidx.test.ext:junit:1.2.1")
    debugImplementation("androidx.compose.ui:ui-test-manifest")
}

/**
 * Incrémente le numéro de version après une construction de release.
 *
 * Écrit à la main plutôt que par `Properties.store` : celui-ci insère un
 * horodatage en commentaire, et le fichier changerait à chaque écriture même
 * sans que le numéro bouge — des diffs pour rien dans l'historique.
 *
 * Sauter un numéro ne coûte rien (Google en accepte jusqu'à 2 100 000 000) ;
 * en réutiliser un coûte un aller-retour. La tâche penche donc du bon côté :
 * deux constructions d'affilée consomment deux numéros, et c'est très bien.
 */
val bumpVersionCode by tasks.registering {
    val fichier = fichierVersion
    val utilise = prochainVersionCode
    doLast {
        fichier.writeText(
            fichier.readText().replace(
                Regex("^versionCode=.*$", RegexOption.MULTILINE),
                "versionCode=${utilise + 1}",
            )
        )
        logger.lifecycle("versionCode $utilise construit — le prochain sera ${utilise + 1}")
    }
}

tasks.matching { it.name == "assembleRelease" || it.name == "bundleRelease" }
    .configureEach { finalizedBy(bumpVersionCode) }
