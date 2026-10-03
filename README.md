# EbookRequest, client iOS

[![Build unsigned .ipa](https://github.com/zlimteck/ebookrequest_ios_app/actions/workflows/build-unsigned-ipa.yml/badge.svg)](https://github.com/zlimteck/ebookrequest_ios_app/actions/workflows/build-unsigned-ipa.yml)

Client natif SwiftUI (iOS / iPadOS) pour **EbookRequest**, une plateforme auto-hébergée de demande et de suivi de livres numériques. Cette app se connecte à ton propre serveur EbookRequest ([app_ebookrequest](https://github.com/zlimteck/app_ebookrequest)), elle ne fonctionne pas seule, il te faut une instance en fonctionnement quelque part.

## Fonctionnalités

- **Demandes de livres** : création, suivi, édition (y compris déjà terminées), scan de code-barres ISBN, pièce jointe manuelle
- **Recherche globale** multi-sources, avec liens directs vers la fiche source (Valentine, Google Books, Hardcover...)
- **Recherche et téléchargement direct** (Valentine, Anna's Archive, LibGen, Fourtoutici)
- **Lecteur intégré EPUB / CBZ / PDF**, avec reprise de lecture synchronisée entre appareils
- **Bibliothèque de lecture** : suivi de ce que tu lis / as lu, tri alphabétique ou récent, badges de synchronisation Hardcover et Calibre-Web
- **Partage public** de la bibliothèque (lien en lecture seule, à la Letterboxd/Goodreads)
- **Page Activité** : flux anonymisé des demandes complétées de l'instance, statistiques et graphique de tendance
- **Succès / gamification** : paliers progressifs, série d'activité, titre cosmétique, cartes de partage
- **Recommandations et tendances**
- **Assistant conversationnel** intégré (modèles Apple on-device/cloud ou serveur)
- **Envoi par email** d'un livre téléchargé
- **Notifications** push (relais APNs auto-hébergeable pour les instances tierces)
- **Espace admin** : utilisateurs, invitations, connecteurs (Valentine, Anna's Archive, LibGen, Fourtoutici, Hardcover, IA...), gestionnaire de fichiers, logs, demandes, relais push, mises à jour
- **Raccourcis Siri / App Intents** : création de demande, téléchargement direct, quota, lecture en cours, marquer un livre comme lu, et plus, à la voix
- **Rafraîchissement en arrière-plan** (BGTaskScheduler)
- **Passkey (Face ID)**, connexion et création
- **Widgets d'écran d'accueil** (petit/moyen/grand/extra-large, configurables et interactifs) : demandes en attente, lecture en cours, couvertures, action "marquer comme lu" sans ouvrir l'app
- **Spotlight** : bibliothèque indexée et recherchable depuis la recherche système
- **Export des données** (JSON/CSV) et suppression de compte

## Build

Le projet expose un unique scheme Xcode (`EbookRequest Full`, bundle `com.ebookrequest.ios.full`), plus une extension WidgetKit embarquée. Nécessite un compte Apple Developer payant (Associated Domains pour Passkey, App Group pour le widget).

## Prérequis

- Xcode 26+ (le projet cible iOS 26.0)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)
- Un compte Apple Developer payant (Associated Domains + App Group)
- Un serveur EbookRequest accessible (URL + token d'accès, ou passkey)

## Démarrage

Le fichier `.xcodeproj` est généré et n'est pas versionné, il faut le (re)générer après chaque modification de `project.yml` :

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

L'app n'est pas publiée sur l'App Store public, le contenu qu'elle permet de consulter (sources tierces citées plus haut) n'est pas destiné à une revue Apple classique.

Elle est disponible via une source AltStore auto-hébergée :

<a href="https://repository.ebookrequest.fr">
  <img src="https://cdn.jsdelivr.net/gh/vapidinfinity/altstore-badges/english_badge.png" alt="Download on AltStore" width="180" height="50" />
</a>

Ajoute `https://repository.ebookrequest.fr` comme source dans AltStore ou SideStore pour installer et mettre à jour l'app directement, sans passer par TestFlight.

## Licence

Projet personnel, usage privé.
