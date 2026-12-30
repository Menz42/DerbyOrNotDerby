<p align="center"><img src="media/grid.png" alt="Derby or Not Derby" width="920"></p>

# Derby or Not Derby

*[English version](README.md)*

Froisser ou ne pas froisser, telle est la question. Projet de fan, non officiel, pour jouer sur PC à **ta propre copie** de Destruction Derby (PlayStation, 1995, version européenne), en deux versions entre lesquelles tu passes quand tu veux :

- **Enhanced** : circuits, voitures, lumière, ombres, fumée, public et dégâts redessinés en haute définition, jusqu'à 60 images/s, moteur V8 et speaker d'arène américaine.
- **Original** : l'image et le son de 1995, en 4:3.

> **Le jeu n'est pas fourni.** Il te faut l'image de ton propre disque, version européenne **SCES-00008**. Rien du jeu ne se trouve dans ce dépôt ni dans ses téléchargements : ni code, ni image, ni son, ni circuit. Tout est fabriqué sur ton ordinateur à partir de ton disque.

## Ce qu'il faut

- Windows 10 ou 11 en 64 bits, ou Linux, avec une carte graphique compatible Vulkan
- L'image de ton disque : un fichier `.cue` et ses fichiers `.bin`, dans le même dossier
- [Python 3.11 ou plus récent](https://www.python.org/downloads/) (sous Windows, coche « Add python.exe to PATH »)
- Une connexion Internet au premier lancement, et environ 5 Go libres

## Démarrer

1. Télécharge l'archive dans la page **Releases** et extrais-la dans un dossier à toi (pas dans Program Files).
2. Lance `DerbyOrNotDerby.exe` (`DerbyOrNotDerby` sous Linux). Un film d'introduction d'une minute passe d'abord : une touche, un bouton ou un clic le passe.
3. Dans le menu, va sur **Image disque** et choisis ton fichier `.cue`.
4. Choisis **JOUER**.

La première fois seulement, le jeu est fabriqué à partir de ton disque : compte 10 à 30 minutes. Chaque circuit est ensuite préparé à sa première visite, en quelques secondes.

L'archive n'est pas signée : Windows peut afficher un avertissement au lancement.

## Menu

| Réglage | Choix |
| --- | --- |
| Image disque | ton fichier `.cue`, vérifié avant chaque partie |
| Version | Enhanced ou Original |
| Résolution | Auto (60 images/s), 720p, 900p, 1080p, 1440p, 4K, selon ton écran |
| Effets | Auto, Fluide, Beau, Très beau, Maximum |
| Affichage | plein écran ou fenêtre |
| Speaker | arène américaine ou voix d'origine |
| Langue | français ou anglais |

Les menus à l'intérieur du jeu restent dans la langue de ton disque.

## Commandes

| Action | Clavier | Manette |
| --- | --- | --- |
| Accélérer, freiner | Haut, Bas | Croix / A ou gâchette droite, Carré / X ou gâchette gauche |
| Tourner | Gauche, Droite | Croix directionnelle ou stick gauche |
| Valider | Entrée | Croix / A |
| Pause | P | Start |
| **Original / Enhanced** | **O** | **clic sur le stick gauche** |
| Speaker : arène ou voix d'origine | J | |
| Textures d'origine seulement | T | |
| Voitures d'origine | V | |
| Effets 1 à 4, 0 pour Auto | 1 2 3 4 0 | |
| Menus en 4:3 ou pleine largeur | F10 | |
| Plein écran | F11 | |
| Quitter | Échap | |

## En cas de problème

- **La fabrication a échoué** : ouvre `build-log.txt`, à côté du jeu. Les dernières lignes disent pourquoi.
- **« Ce disque n'est pas Destruction Derby dans la version européenne attendue »** : seule la version SCES-00008 fonctionne. La piste 1 doit faire 17 505 936 octets, MD5 `404b066fdb3ca0e6df736693e3a302c7`.
- **Ce n'est pas fluide** : mets Résolution et Effets sur Auto, ou choisis 720p.

## Fabriquer depuis les sources

```
git clone <ce dépôt>
tools/build_game.sh "/chemin/Destruction Derby (Europe).cue"      # tools\build_game.cmd sous Windows
```

Cette commande fabrique la partie jeu. Pour la partie Enhanced, ouvre `godot/` dans [Godot 4.7](https://godotengine.org) et exporte-la à côté de ce fichier. `tools/make_release.py` prépare l'archive pour les joueurs.

Le film d'introduction (`godot/intro.ogv`) est trop gros pour le dépôt ; sans lui, le jeu s'ouvre directement sur son menu.

Principe : [psxrecomp](https://github.com/RetroPortingToolKit/psxrecomp) transforme le programme de ton disque en programme PC. Il tourne sans se montrer et indique à la partie Godot où se trouve chaque chose, 25 fois par seconde ; Godot dessine l'image.

## Launchers

`recomplauncher.json` décrit le jeu pour [RecompLauncher](https://recomplauncher.com) et les autres launchers. Pour démarrer sans passer par le menu : `DerbyOrNotDerby -- "disque=/chemin/jeu.cue"`, avec au choix `mode=original`, `lignes=1080`, `qualite=3`, `ecran=fenetre`, `speaker=origine`, `langue=fr`.

Les cartes mémoire sont dans le dossier `saves`, à côté du jeu. Les réglages et les circuits préparés sont dans le dossier habituel des jeux Godot (`%APPDATA%\Godot\app_userdata\Derby or Not Derby` sous Windows). Si `RECOMPLAUNCHER_DATA` est défini, tout va dans ce dossier.

## Licence

Gratuit, pour un usage **non commercial** uniquement : voir [LICENSE.md](LICENSE.md) et [NOTICE.md](NOTICE.md). Destruction Derby est une marque de Sony Interactive Entertainment. Elle n'est citée ici que pour indiquer le disque nécessaire. Ce projet n'est ni fait, ni approuvé, ni soutenu par Sony ou par les développeurs du jeu.
