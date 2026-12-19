import Foundation

/// Hand-maintained history of what changed in the *app itself*, version by version — not to be
/// confused with `Release` (the server's own GitHub release feed, admin-only). Add a new entry
/// at the top of `AppChangelogEntry.all` whenever a new version ships.
struct AppChangelogEntry: Identifiable {
    let version: String
    let date: String
    let highlights: [String]

    var id: String { version }
}

extension AppChangelogEntry {
    static let all: [AppChangelogEntry] = [
        AppChangelogEntry(
            version: "0.1.34",
            date: "19 décembre 2026",
            highlights: [
                "Lecteur : affichage du nombre de pages restantes avant la fin du chapitre en cours",
                "Lecteur : recherche en texte intégral dans le livre",
                "Lecteur : signets manuels, consultables dans la table des matières",
                "Lecteur : réglages de marges de page et d'espacement des mots/lettres",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.33",
            date: "26 novembre 2026",
            highlights: [
                "Lecteur : nouvelle option de défilement continu (réglages de lecture > Affichage), en plus du mode pages",
                "Activité de l'instance : correction de l'alignement des couvertures de livres quand un titre passe sur deux lignes",
                "Mise à jour de Readium (moteur du lecteur intégré) vers la version 3.11.1",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.32",
            date: "8 novembre 2026",
            highlights: [
                "Assistant (Apple, sur l'appareil / cloud privé) : nouveaux outils pour gérer sa bibliothèque de lecture, suivre ou ne plus suivre un auteur, consulter les prochaines sorties et les tendances du mois, chercher sur Prowlarr, consulter ses notifications, son profil et ses succès",
                "Nouveau thème Noël (réglages > apparence), avec sa propre icône",
                "Nouvelle icône de l'app (et de l'écran de lancement), déclinée pour chaque thème de couleur",
                "Correction : Prowlarr n'apparaissait pas dans « Rechercher sur les connecteurs » depuis une demande en admin",
                "Correction : les libellés du graphique « Répartition des demandes » (tableau de bord admin) étaient tronqués et mal alignés avec leurs barres, et les barres de faible valeur avaient un rendu déformé",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.31",
            date: "26 octobre 2026",
            highlights: [
                "Correction : l'envoi d'un gros fichier par l'admin (upload par blocs) affichait « Impossible de lire la réponse du serveur » alors que le fichier arrivait bien sur le stockage distant, suite à un changement du format de réponse côté serveur",
                "Admin > Fiche de demande : message de confirmation après l'envoi d'un fichier, l'association d'un fichier existant ou l'enregistrement d'un lien (notamment utile sur une demande déjà complétée, où rien d'autre ne changeait visuellement)",
                "Admin > Fiche de demande : refonte visuelle de la section « Lien de téléchargement », avec de vrais boutons au lieu de liens bleus empilés",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.30",
            date: "25 octobre 2026",
            highlights: [
                "Nouvelle demande : affichage de l'année de sortie et du nombre de pages sur les résultats de recherche Google Books, comme sur la version web",
                "Nouveau : Prochaines sorties (accessible depuis Mes demandes), liste globale des parutions à venir agrégée depuis la BnF et Hardcover, avec filtre par source et tri",
                "Admin > Connecteurs & réglages : réglages pour Suivi d'auteurs (activation, nombre maximum d'auteurs suivis par utilisateur) et Prochaines sorties (activation, langue Hardcover)",
                "Admin > Connecteurs & réglages : sections réorganisées par groupe logique (recherche/téléchargement, métadonnées, découverte, IA, notifications/infrastructure)",
                "Admin > Santé des services : ajout du flux BnF Nouveautés Éditeurs avec le nombre d'annonces à venir",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.29",
            date: "24 octobre 2026",
            highlights: [
                "Nouveaux raccourcis Siri : « Suis l'auteur... » et « Dernières sorties des auteurs suivis » (accessibles depuis l'app Raccourcis)",
                "Spotlight (recherche iOS) indexe désormais aussi Mes demandes, en plus de la Bibliothèque",
                "iPad + clavier physique : raccourcis clavier pour naviguer entre les onglets (Cmd+1 à 4) et créer une nouvelle demande (Cmd+N)",
                "Nouveau widget « Auteurs suivis », affichant les dernières sorties détectées sur l'écran d'accueil",
                "Handoff : une recherche en cours peut être reprise sur un autre appareil connecté au même compte iCloud, et le livre ouvert dans le lecteur lance directement la lecture si le fichier y est déjà téléchargé (sinon ouvre la fiche de la demande)",
                "Auteurs suivis : les auteurs sans photo de profil affichent leurs initiales au lieu d'un cercle vide, et les photos sont mises en cache le temps de la session",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.28",
            date: "24 octobre 2026",
            highlights: [
                "Nouveau : Auteurs suivis (accessible depuis Profil), suivez un auteur pour être notifié de ses nouvelles sorties, avec demande automatique optionnelle, suggestions personnalisées et fil des dernières sorties détectées",
                "Réglages > Hardcover : bouton pour importer les auteurs déjà suivis sur le compte Hardcover personnel, en plus de l'import de la bibliothèque déjà existant",
                "Auteurs suivis : les suggestions sont déplacées sur leur propre page « Recommandations IA », ouverte depuis une carte dédiée, comme sur Mes demandes",
                "Profil : badge sur la carte « Auteurs suivis » indiquant le nombre de nouvelles sorties non vues",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.27",
            date: "23 octobre 2026",
            highlights: [
                "Lecteur : affichage du numéro de page (ex. page 8/504) dans la barre de titre, pour l'EPUB, le PDF et les bandes dessinées",
                "Correction : le succès « discussion avec l'IA » ne comptait pas les messages répondus par les modèles Apple on-device/Private Cloud Compute (seule la version serveur du chatbot était comptée)",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.26",
            date: "16 octobre 2026",
            highlights: [
                "Admin > Connecteurs & réglages : badge « Indisponible » directement sur la section concernée en cas d'erreur (y compris client de téléchargement, fournisseur email, flux RSS et LibGen), et nouvel ordre des onglets plus logique",
                "Admin > Sauvegarde : statut de connexion affiché directement par destination distante, vérifié automatiquement et conservé d'une visite à l'autre",
                "Admin > Stockage des ebooks : statut de connexion affiché directement sur l'écran (vérifié automatiquement, conservé d'une visite à l'autre), confirmation avant de lancer une migration vers le distant, et notification à la fin d'une migration",
                "Correction : échec de régénération des recommandations IA affiché nulle part quand des recommandations existaient déjà",
                "Correction : chargement des connecteurs ralenti depuis l'ajout des badges d'erreur",
                "Correction : build CI cassé depuis la 0.1.24 (dépendance Readium mise à jour)",
                "Admin > Tableau de bord : « Stockage uploads » renommé « Stockage des ebooks », reflète désormais le bon total quel que soit le mode actif (local/WebDAV/S3)",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.25",
            date: "15 octobre 2026",
            highlights: [
                "Admin : nouvel écran Stockage des ebooks (mode local/WebDAV/S3, test de connexion, migration avec suivi de progression)",
                "Admin > Gestionnaire de fichiers : badge indiquant le mode de stockage actif (WebDAV/S3) quand ce n'est pas le stockage local",
                "Admin > Tableau de bord : Santé des services inclut maintenant le stockage des ebooks et chaque destination de sauvegarde distante",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.24",
            date: "14 octobre 2026",
            highlights: [
                "Admin : nouvel écran Sauvegarde (export manuel, planification automatique, destinations distantes S3/WebDAV, historique)",
                "La restauration d'une sauvegarde reste volontairement réservée à l'administration web, opération irréversible",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.23",
            date: "9 octobre 2026",
            highlights: [
                "Admin > Connecteurs : le client de téléchargement peut être préremplis automatiquement depuis les clients déjà configurés dans Prowlarr",
                "Admin > Connecteurs : recherche pour filtrer la liste des indexeurs Prowlarr et leurs catégories",
                "Admin > Utilisateurs : affichage de la date d'inscription, de la dernière connexion, de la dernière activité et des statistiques de demandes (total, complétées, en attente)",
                "Correction : le nom du site Valentine apparaissait en toutes lettres dans la recherche admin multi-connecteurs",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.22",
            date: "8 octobre 2026",
            highlights: [
                "Nouveau connecteur Prowlarr (indexeurs torrent/NZB) avec téléchargement automatique réel, suivi en arrière-plan jusqu'à ce que le fichier soit prêt",
                "Admin > Connecteurs : configuration Prowlarr (URL, clé API), sélection des catégories et activation par indexeur, et client de téléchargement (qBittorrent/rTorrent/Deluge/Transmission, volume local ou WebDAV)",
                "Nouvelles demandes : onglet « Prowlarr » dans la recherche directe, avec affichage nettoyé des titres de release",
                "Admin : Prowlarr apparaît aussi dans Santé des services et dans le filtre des logs de téléchargement",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.21",
            date: "7 octobre 2026",
            highlights: [
                "Correction : installée via AltStore/SideStore avec son propre certificat, l'app pouvait échouer à se connecter (erreur Keychain) au lieu de garder la session active",
                "Correction : dans la même situation, le widget restait vide même une fois connecté",
                "Admin > Connecteurs : nouveau champ secret webhook pour Resend (facultatif, sert uniquement à vérifier les notifications de statut d'envoi)",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.20",
            date: "4 octobre 2026",
            highlights: [
                "Admin > Connecteurs : prise en charge d'un nouveau connecteur de recherche, sans téléchargement automatique",
                "Admin : ce connecteur apparaît aussi dans Santé des services et dans le filtre des logs de téléchargement",
                "Admin > Connecteurs : Anna's Archive accepte maintenant une clé API de compte membre payant (facultatif), pour un téléchargement direct plus fiable (la recherche reste bloquée par leur protection anti-bot quel que soit l'abonnement) (build 2)",
                "Correction : la progression de lecture pouvait rester bloquée à 98-99% même en terminant un livre (EPUB) ou une BD/manga/comics (CBZ) jusqu'à la toute dernière page (build 3)",
                "Lecteur et Bibliothèque : atteindre 100% de progression marque maintenant le livre comme lu automatiquement (build 3)",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.19",
            date: "3 octobre 2026",
            highlights: [
                "Demandes : boutons « Voir sur… » pour consulter la fiche du livre (Valentine, Fourtoutici, Google Books, Hardcover ou tout autre site déjà enregistré), avec repli automatique vers une recherche Google Books/Hardcover si aucun lien n'est encore disponible",
                "Admin > Connecteurs : LibGen et Fourtoutici peuvent maintenant être activés et configurés depuis l'app (URL du miroir, test d'accès), comme Anna's Archive, alors qu'ils n'étaient accessibles qu'au web jusqu'ici",
                "Admin : possibilité de supprimer une demande d'un geste (glisser sur la ligne), quel que soit son statut (en attente, complétée, signalée...), pas seulement les siennes en attente ou annulées",
                "Correction : les boutons d'action irréversible (supprimer, déconnecter une session...) prenaient la teinte de l'app au lieu du rouge habituel, sur un glissement comme ailleurs",
                "Siri/Raccourcis : nouvelle commande « Marque [livre] comme lu », avec reconnaissance du vrai titre plutôt qu'une dictée libre",
                "Siri/Raccourcis : nouvelle commande « Combien de livres prêts à lire ? »",
                "Siri/Raccourcis : les réponses sur le quota et la lecture en cours s'accompagnent maintenant d'un aperçu visuel, pas seulement d'une réponse parlée",
                "Widget : nouvelle taille plein écran sur les appareils compatibles, qui liste en même temps vos demandes en attente, vos lectures en cours et vos livres prêts à lire, chacun cliquable vers le bon écran",
                "Correction : toucher une lecture en cours depuis le widget ouvrait toujours Demandes au lieu du livre concerné",
                "Widget : possibilité de choisir ce qu'affiche chaque widget (demandes en attente, lecture en cours ou livres prêts à lire) depuis « Modifier le widget »",
                "Widget : un bouton sur chaque livre prêt à lire permet de le marquer comme lu directement, sans ouvrir l'app",
                "Widget : les couvertures des livres s'affichent maintenant aussi sur les demandes en attente et les lectures en cours, plus seulement sur les livres prêts à lire",
                "Bibliothèque : nouveau tri par ordre alphabétique (activé par défaut) ou par ajout récent, dans le même menu que le filtre par statut",
                "Correction : toucher le petit widget (nombre de demandes en attente) ouvrait l'app sur le dernier écran affiché au lieu d'aller directement sur Demandes",
                "Widget plein écran : disponible aussi sur iPad, pas seulement iPhone, avec une disposition adaptée au format plus large (build 2)",
                "Widget plein écran et petit widget : le nombre de demandes en attente est maintenant centré, plus lisible (build 2)",
                "Demandes et Bibliothèque : une recherche sans résultat propose désormais de créer la demande ou d'ajouter le livre directement, au lieu d'un message générique (build 3)",
                "Correction : scanner un code-barres ISBN alors que le mode de recherche n'était pas sur « Titre » envoyait l'ISBN au mauvais endroit et ne trouvait jamais rien (build 3)",
                "Nouvelle demande et Ajouter un livre : indicateur « Recherche en cours… » pendant qu'une recherche s'exécute, au lieu d'un écran vide (build 3)",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.18",
            date: "2 octobre 2026",
            highlights: [
                "Bibliothèque : chaque livre affiche maintenant son état de synchronisation avec Hardcover et Calibre-Web (coche si tout est bon, point d'exclamation si une étagère n'a pas pu être assignée, croix en cas d'échec), avec le détail de l'erreur sur la fiche du livre",
                "Admin : l'envoi d'un fichier de plus de 80 Mo se fait maintenant en plusieurs morceaux, pour passer derrière un proxy qui limite la taille des requêtes (Cloudflare...), avec le pourcentage d'envoi affiché et une reprise automatique d'un morceau en cas de coupure réseau",
                "Correction : « Corriger les étagères » (Calibre-Web) pouvait afficher une erreur alors que l'envoi avait réussi, le délai d'attente de l'app étant plus court que le temps que prend le serveur à retrouver le livre",
                "Bibliothèque : toucher le badge Calibre-Web d'un livre en échec ou partiel ouvre directement « Corriger les étagères », et le badge se met à jour une fois la correction faite",
                "Lecteur : la progression et la position de lecture sont aussi enregistrées quand l'app passe en arrière-plan, plus seulement quand vous fermez le lecteur, pour ne rien perdre si iOS ferme l'app",
                "Correction : « Corriger les étagères » n'ignore plus en silence l'échec de l'envoi vers les étagères d'autres comptes (admin)",
                "Correction : Réglages > Calibre-Web > « Découvrir les étagères existantes » affichait « Impossible de lire la réponse du serveur » dès qu'une étagère existait, alors que le serveur répondait correctement. Même défaut corrigé dans « Corriger les étagères », qui pouvait afficher cette erreur après un envoi réussi",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.17",
            date: "1er octobre 2026",
            highlights: [
                "Succès : nouvelle catégorie « Série d'activité », avec vos jours consécutifs affichés en haut de l'écran",
                "Succès : les trophées simples (2FA, Easter egg, Oiseau de nuit...) sont maintenant regroupés dans une seule carte « Autres succès » au lieu d'une carte chacun",
                "Profil : titre cosmétique (votre palier de succès le plus prestigieux) affiché à côté de votre pseudo, masquable dans Réglages",
                "Correction : l'app pouvait planter à l'ouverture en touchant une notification de demande complétée (build 2 : le premier correctif n'avait pas suffi, le vrai problème venait d'ailleurs dans le code de la notification)",
                "Correction : les livres téléchargés pouvaient disparaître après une mise à jour de l'app ou un redémarrage du téléphone, obligeant à les retélécharger",
                "Lecteur : la position exacte dans un livre se synchronise maintenant entre vos appareils, plus seulement le pourcentage de progression (build 3)",
                "Correction : cet écran ne se réaffichait pas d'un build à l'autre pour une même version, même quand son contenu changeait (build 3)",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.16",
            date: "30 septembre 2026",
            highlights: [
                "Nouveau : page Activité, flux des derniers livres complétés sur l'instance (anonymisé), statistiques, tendance sur 30 jours, accessible depuis Profil",
                "Nouveau : partage public en lecture seule de votre bibliothèque via un lien (façon Letterboxd), avec option d'inclure ou non vos notes, dans Réglages",
                "Demandes : possibilité de modifier une demande même une fois terminée, avec un champ Catégorie et un bouton pour récupérer les métadonnées automatiquement",
                "Admin : édition complète d'une demande (titre, auteur, catégorie, format...) quel que soit son statut",
                "Bibliothèque : nouveau filtre « En cours » pour retrouver les livres entamés mais pas terminés",
                "Deux nouveaux succès : « Bibliothèque partagée » et « Curieux de l'activité »",
                "Admin : bouton « Révoquer mon accès » pour le relais de notifications push",
                "Réglages → Application : nouvelle page Crédits listant les bibliothèques open source utilisées",
                "Correction : message d'erreur plus clair quand la création d'une passkey échoue à cause d'un gestionnaire de mots de passe tiers (Bitwarden, 1Password...)",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.15",
            date: "29 septembre 2026",
            highlights: [
                "Nouveau : lecteur intégré pour lire vos EPUB, bandes dessinées (CBZ) et PDF directement dans l'app, sans passer par une autre application",
                "Lecteur : table des matières, réglages de lecture (thème clair/sombre/sépia, taille de police, interligne, justification, police), plein écran",
                "Lecteur : reprise de la lecture exactement là où vous vous êtes arrêté, et la progression se met à jour automatiquement dans Bibliothèque",
                "Lecteur : le vrai format du fichier téléchargé est maintenant utilisé pour l'ouvrir (au lieu d'être deviné), pour une détection fiable des EPUB/CBZ/PDF",
                "Profil : la section « En cours de lecture » affiche maintenant tous vos livres en cours (au lieu d'un seul), et un tap ouvre directement le lecteur si le livre est déjà téléchargé",
                "Bibliothèque et Demandes : les boutons de lecture et de téléchargement ont été simplifiés et harmonisés visuellement, et la carte d'informations du livre a désormais un titre comme les autres sections",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.14",
            date: "28 septembre 2026",
            highlights: [
                "Bibliothèque : bouton « Corriger les étagères » Calibre-Web accessible directement depuis la fiche d'un livre, plus besoin de passer par Mes demandes",
                "Nouvelle demande : les étagères Calibre-Web sélectionnées sont désormais mémorisées d'une demande à l'autre",
                "Nouvelle demande : correction du bouton « Options avancées » qui disparaissait une fois les résultats d'une recherche par auteur/série affichés",
                "Mes demandes, Bibliothèque et Admin : le filtre et le tri choisis sont maintenant mémorisés d'une ouverture à l'autre",
                "Bibliothèque : le statut « Lu » se met à jour immédiatement au lieu d'attendre la réponse du serveur, et la date de fin de lecture s'affiche désormais",
                "Bibliothèque : notation par étoiles rapprochée du bouton « Marquer comme lu », remplace l'ancien interrupteur peu naturel",
                "Bibliothèque et Demandes : boutons « Lire »/« Ouvrir » et « Envoyer par email » désormais côte à côte",
                "Accessibilité : plusieurs actions (marquer une notification comme lue, noter un livre) étaient injoignables avec VoiceOver, désormais corrigées",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.13",
            date: "27 septembre 2026",
            highlights: [
                "Demandes : la discussion devient un vrai écran de messagerie (bulles, séparateurs par jour, badge de messages non lus), accessible via une icône en haut de la fiche",
                "Admin : accès à la discussion de chaque demande, jusqu'ici invisible côté admin",
                "Une notification pousse directement vers la bonne fiche admin quand un utilisateur répond à une demande",
                "Gestionnaire de fichiers : nombre de fichiers et poids total affichés en haut de la liste",
                "Correction : les icônes de la barre d'outils avaient des couleurs et des tailles incohérentes selon les écrans, maintenant harmonisées partout",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.12",
            date: "27 septembre 2026",
            highlights: [
                "Admin : nouvel écran « Gestionnaire de fichiers » pour renommer, supprimer ou envoyer un fichier sur le serveur, avec recherche, tri et actions au balayage",
                "Succès : nouveau style de carte pour le partage d'un trophée, avec le palier atteint affiché, et bouton de partage déplacé en haut de l'écran",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.11",
            date: "26 septembre 2026",
            highlights: [
                "Profil : nouvel écran « Succès » avec vos trophées débloqués (demandes, lecture, discussions IA, synchronisations, ancienneté...), classés par catégories à paliers puis succès simples",
                "Succès : possibilité de partager un trophée débloqué sous forme de carte visuelle",
                "Une notification pousse directement vers l'écran Succès quand vous débloquez un nouveau trophée",
                "Admin : correction du bouton « Vérifier le statut » du relais push, qui envoyait parfois un token invalide",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.10",
            date: "23 septembre 2026",
            highlights: [
                "Admin : demande d'accès à un relais de notifications push simplifiée, avec un message de confirmation clair et un bouton pour vérifier soi-même si la demande a été approuvée",
                "Admin : nouvel écran « Gestion du relais push » pour approuver ou refuser les demandes d'accès et voir les instances actives",
                "Admin : pastilles sur le menu (Toutes les demandes, Connecteurs, Relais push, Mises à jour) quand quelque chose nécessite votre attention, avec un rappel de ce qu'elles signifient en ouvrant la section",
                "Réglages : chaque bloc (Valentine, Google Books, Hardcover, IA, proxy, email...) affiche maintenant ses propres erreurs directement sous son bouton, plus besoin de remonter en haut de l'écran",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.9",
            date: "21 septembre 2026",
            highlights: [
                "Assistant IA : il peut maintenant répondre avec l'IA d'Apple (Apple Intelligence, sur l'appareil), en plus du serveur. Il consulte vos demandes, votre bibliothèque et vos statistiques, cherche un livre et crée une demande après votre confirmation, sans jamais inventer de titre",
                "Assistant IA : un sélecteur de moteur (automatique, Apple, serveur), la réponse qui s'écrit au fil de l'eau et des questions d'exemple sur l'écran vide",
                "Écran de connexion : l'adresse du serveur est mémorisée et préremplie, même après une déconnexion",
                "Notifications : toucher une notification de demande (livre prêt, annulation...) ouvre directement la fiche concernée, une fois le serveur à jour",
                "Correction : dans Recommandations IA et Tendances, toute la carte d'un livre est maintenant cliquable, pas seulement le titre",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.8",
            date: "20 septembre 2026",
            highlights: [
                "Partage de lien renforcé : le titre est nettoyé (Amazon, Fnac, Babelio...), l'ISBN est utilisé quand il est présent, et l'auteur, la couverture, le résumé, le nombre de pages et la date de publication sont récupérés automatiquement",
                "Partage de lien : un menu « Autres correspondances » permet de choisir un autre livre si le premier résultat n'est pas le bon",
                "Réglages : nouvelle section « Mes données » pour exporter toutes vos données (JSON) ou votre bibliothèque de lecture (CSV)",
                "Réglages : possibilité de supprimer son compte (non disponible pour les comptes administrateur)",
                "Réglages → Application : consultation des conditions d'utilisation et de la politique de confidentialité",
                "Nouvelle notification « Date de sortie atteinte » (push et email, avec un réglage dans les préférences email) quand un livre demandé est enfin sorti",
                "Réglages → Hardcover : affichage de la date de dernière synchronisation",
                "Widget moyen et grand format : il affiche maintenant vos derniers livres prêts à lire (couverture et titre) en plus des demandes en attente, et un tap ouvre directement la fiche du livre",
                "Bibliothèque : la couverture d'un livre issu d'une demande est récupérée automatiquement depuis la demande, et la recherche de couverture manquante est plus fiable",
                "Admin → Logs : les nouvelles actions (modification de réglage, compte supprimé, tâche automatique) sont traduites",
                "Admin → Fournisseur IA : liste des modèles OpenAI et Claude disponibles chargée en direct, et réglages de la génération mensuelle des bestsellers et du rafraîchissement hebdomadaire des recommandations",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.7",
            date: "18 septembre 2026",
            highlights: [
                "Nouveau : partage depuis Safari ou une autre app (Amazon, Fnac...) pour créer une demande directement, sans ouvrir EbookRequest",
                "La Bibliothèque est désormais indexée dans la recherche iOS (Spotlight) : un tap sur un résultat ouvre directement la fiche du livre",
                "Nouveau : envoyer le livre d'une demande complétée par email (vers son adresse ou une adresse libre), depuis Demandes et Bibliothèque",
                "Admin : recherche manuelle sur les connecteurs (Valentine, Anna's Archive, LibGen, Fourtoutici) directement depuis une demande, avec téléchargement en un tap",
                "Réglages : nouvelle section Hardcover (activation, clé API, test, synchronisation manuelle et import de la bibliothèque)",
                "Admin : quota d'envois par email configurable par utilisateur",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.6",
            date: "17 septembre 2026",
            highlights: [
                "Bibliothèque : fiche livre étoffée avec résumé, catégorie, pages et date de publication récupérés automatiquement",
                "Nouvelle demande : le résumé du livre s'affiche désormais aussi sur l'étape de confirmation, avant l'envoi",
                "Les résumés longs sont repliés avec un bouton « Voir plus », dans Bibliothèque, Demandes et Nouvelle demande",
                "Réglages : nouvel écran « Téléchargements » listant les livres en cache localement, avec taille occupée, suppression individuelle et bouton pour tout vider",
                "Les recherches de résumé/couverture ne sont plus refaites inutilement en rouvrant la même fiche pendant la session",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.5",
            date: "17 septembre 2026",
            highlights: [
                "Cet écran « Quoi de neuf » s'affiche désormais automatiquement une fois après chaque mise à jour",
                "Admin : possibilité de corriger les étagères Calibre-Web d'une demande déjà complétée, et de la pousser vers d'autres comptes",
                "Admin : nouvel onglet « Téléchargements » dans les Logs, avec filtres (connecteur, résultat, mode de recherche)",
                "Admin : possibilité de réutiliser un fichier déjà présent sur le serveur pour une demande, en plus du lien externe et du téléversement",
                "Notifications et Admin → Logs : classement par jour, comme sur Mes demandes",
                "Réglages : section Calibre-Web réorganisée (étagères en pastilles, groupes mieux séparés)",
                "Admin : section « Lien de téléchargement » de la fiche demande réorganisée en 3 groupes clairs (lien, téléversement, fichier existant)",
                "Correction : revenir sur un livre déjà téléchargé dans la Bibliothèque le retéléchargeait à chaque fois au lieu de proposer directement de l'ouvrir",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.4",
            date: "17 septembre 2026",
            highlights: [
                "Correction : se déconnecter puis se reconnecter avec un autre compte sur le même serveur pouvait afficher les données du compte précédent",
                "Mode hors ligne léger : Mes demandes, Bibliothèque de lecture et Profil restent consultables (dernière version connue) sans réseau, avec un indicateur discret",
                "Recherche Valentine : affichage du quota restant sur le compte, et de ta part personnelle si un admin en a configuré une sur le compte partagé",
                "Admin : quota Valentine configurable par utilisateur (défaut 5 téléchargements / 7 jours), depuis la même fiche que le quota de demandes",
                "Nouveau raccourci Siri « Quel est mon quota de demandes ? », qui répond directement sans ouvrir l'app",
                "Réglages → Commandes Siri : la liste reprend maintenant tous les raccourcis disponibles",
                "Réglages : une icône distincte pour chaque section",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.3",
            date: "15 septembre 2026",
            highlights: [
                "Notifications push en temps réel via les serveurs Apple (si le serveur les prend en charge, sinon l'app continue de vérifier périodiquement en arrière-plan comme avant)",
                "Deux nouveaux raccourcis Siri qui répondent directement sans ouvrir l'app : « Combien de demandes en attente ? » et « Qu'est-ce que je suis en train de lire ? »",
                "Nouveau mode de recherche « Manuel » : remplissez titre et auteur puis récupérez automatiquement les métadonnées (couverture, résumé, date…), ou saisissez tout à la main",
                "Admin : possibilité de créer une demande pour le compte d'un autre utilisateur, depuis la sheet « Options avancées »",
                "La sheet « Étagères » devient « Options avancées » et regroupe désormais étagères Calibre-Web et compte cible",
                "Sessions actives : icône dédiée pour les sessions de l'app, plus de point d'interrogation",
                "Le bouton « Se connecter avec Face ID » ne s'affiche plus que pour les domaines qui le prennent réellement en charge",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.2",
            date: "13 septembre 2026",
            highlights: [
                "Passkey (Face ID) disponible sur un domaine supplémentaire",
                "Profil : statistiques complètes des demandes (en attente, annulées, téléchargées) avec barre de progression",
                "Profil : sections Calibre-Web et Hardcover, affichées uniquement si activées",
                "Admin : graphique des demandes par semaine et répartition par statut",
                "Admin : sections Téléchargements automatiques, IA et Stockage",
                "Widget d'écran d'accueil (petit, moyen, grand) affichant vos demandes en attente et votre lecture en cours, dans la couleur choisie dans l'app",
                "Profil : accès admin déplacé en haut de l'écran (icône bouclier), plus discret qu'en bas de page",
                "Profil : carte du compte remontée en haut de l'écran",
                "Admin : la santé des services se vérifie automatiquement à l'ouverture, plus besoin d'appuyer sur « Vérifier »",
                "Choix de l'étagère Calibre-Web au moment du téléchargement (bouton dédié dans la barre d'outils), et possibilité pour les admins de pousser aussi vers les étagères d'autres utilisateurs",
                "Correction : les cartes de résultats (Google Books, Valentine, Fourtoutici) n'étaient cliquables que sur le texte, pas sur toute la carte",
                "Correction : le popup « Création et téléchargement » restait invisible pendant l'écran des livres d'un auteur, et manquait de contraste",
                "Correction : le widget en grand affichait un grand vide en l'absence de lecture en cours",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.1",
            date: "13 septembre 2026",
            highlights: [
                "Ajout de cet écran « Nouveautés »",
                "Correction : le popup de confirmation de téléchargement direct (Valentine, recherche par auteur) n'apparaissait qu'au retour en arrière",
                "Correction : chevron en double sur les résultats de recherche par auteur (Valentine)",
                "Correction : titres et séries tronqués dans les résultats de recherche",
                "Le rafraîchissement (tirer vers le bas) force une vraie revérification dans Admin > Mises à jour",
            ]
        ),
        AppChangelogEntry(
            version: "0.1.0",
            date: "12 septembre 2026",
            highlights: [
                "Connexion et création de passkey (Face ID), build Full uniquement",
                "Raccourcis Siri pour le téléchargement direct",
            ]
        ),
    ]
}
