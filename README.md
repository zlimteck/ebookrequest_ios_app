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
- **Passkey (Face ID)** — connexion et création, disponible uniquement dans le build Full (voir ci-dessous)

## Deux cibles de build

Le projet expose deux schemes Xcode qui partagent le même code source :

| Scheme | Bundle ID | Ce qu'il permet |
|---|---|---|
| `EbookRequest` | `com.ebookrequest.ios` | Build "Lite" — connexion par token, installable via un compte Apple gratuit (sideload) |
| `EbookRequest Full` | `com.ebookrequest.ios.full` | Build complet — ajoute la connexion/création de Passkey (Face ID), nécessite un compte Apple Developer payant (Associated Domains) |

Le code spécifique au build Full est isolé derrière `#if FULL_BUILD`, activé uniquement sur la cible `EbookRequestFull` via `SWIFT_ACTIVE_COMPILATION_CONDITIONS`.

## Prérequis

- Xcode 26+ (le projet cible iOS 26.0)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)
- Un serveur EbookRequest accessible (URL + token d'accès, ou passkey pour le build Full)

## Démarrage

Le fichier `.xcodeproj` est généré et n'est pas versionné — il faut le (re)générer après chaque modification de `project.yml` :

```bash
xcodegen generate
open EbookRequest.xcodeproj
```

Choisis le scheme `EbookRequest` ou `EbookRequest Full` selon le build voulu, puis lance sur simulateur ou appareil.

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

L'app n'est pas publiée sur l'App Store public — le contenu qu'elle permet de consulter (sources tierces citées plus haut) n'est pas destiné à une revue Apple classique. Distribution actuelle :

- **Build Lite** : IPA signée et partagée manuellement, sideload avec un compte Apple gratuit
- **Build Full** : distribution via **TestFlight en test interne** (pas de revue Apple sur ce canal), réservé aux membres explicitement ajoutés à l'équipe App Store Connect

## Licence

Projet personnel, usage privé.
