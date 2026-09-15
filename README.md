# EbookRequest — Client iOS

Client natif SwiftUI (iOS / iPadOS) pour **EbookRequest**, une plateforme auto-hébergée de demande et de suivi de livres numériques. Cette app se connecte à ton propre serveur EbookRequest ([app_ebookrequest](https://github.com/zlimteck/app_ebookrequest)) — elle ne fonctionne pas seule, il te faut une instance en fonctionnement quelque part.

## Fonctionnalités

- **Demandes de livres** : création, suivi, édition, scan de code-barres ISBN
- **Recherche globale** multi-sources
- **Recherche et téléchargement direct** (Valentine, Anna's Archive, Fourtoutici)
- **Bibliothèque de lecture** : suivi de ce que tu lis / as lu
- **Recommandations & tendances**
- **Assistant conversationnel** intégré
- **Notifications**
- **Espace admin** : utilisateurs, invitations, connecteurs, logs, demandes, mises à jour
- **Raccourcis Siri** : création de demande et téléchargement direct à la voix
- **Rafraîchissement en arrière-plan** (BGTaskScheduler)
- **Passkey (Face ID)** — connexion et création
- **Widget d'écran d'accueil** (petit/moyen/grand) — demandes en attente et lecture en cours

## Build

Le projet expose un unique scheme Xcode (`EbookRequest Full`, bundle `com.ebookrequest.ios.full`), plus une extension WidgetKit embarquée. Nécessite un compte Apple Developer payant (Associated Domains pour Passkey, App Group pour le widget) — pas de variante gratuite/sideload, l'app est distribuée exclusivement via TestFlight (test interne).

## Prérequis

- Xcode 26+ (le projet cible iOS 26.0)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)
- Un compte Apple Developer payant (Associated Domains + App Group)
- Un serveur EbookRequest accessible (URL + token d'accès, ou passkey)

## Démarrage

Le fichier `.xcodeproj` est généré et n'est pas versionné — il faut le (re)générer après chaque modification de `project.yml` :

```bash
xcodegen generate
open EbookRequest.xcodeproj
```

Lance le scheme `EbookRequest Full` sur simulateur ou appareil.

## Structure du projet

```
EbookRequest/
├── Core/            # Réseau, thème, composants partagés
├── Features/        # Un dossier par écran/fonctionnalité
├── Services/         # Couche d'accès à l'API serveur
└── Resources/        # Assets, icônes, launch screen
EbookRequestTests/     # Tests unitaires
project.yml            # Source de vérité pour la config Xcode (XcodeGen)
```

## Distribution

L'app n'est pas publiée sur l'App Store public — le contenu qu'elle permet de consulter (sources tierces citées plus haut) n'est pas destiné à une revue Apple classique. Distribution via **TestFlight en test interne** uniquement (pas de revue Apple sur ce canal), réservée aux membres explicitement ajoutés à l'équipe App Store Connect.

## Licence

Projet personnel, usage privé.
