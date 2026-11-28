# Portraits des maîtres — « Devinez le coup »

Les médaillons des grands maîtres (`ChessLab/Resources/master_portraits/<nom>.jpg`, 256 px, ~20 Ko) sont des
DESSINS obtenus par traitement d'image — « crayon sur papier doré » — d'après des photos de Wikimédia Commons.

```sh
python -I fetch.py <dossier>      # photo principale de la page Wikipédia de chaque joueur → <dossier>/src, sources.json
python -I override.py <dossier>   # photos choisies à la main (Capablanca 1920, Marshall, Spielmann, Larsen 1970, Kasparov 1988 de face)
python -I batch.py <dossier>      # visage (OpenCV < 5, sinon CROPS à la main) → croquis → <dossier>/out/<nom>.jpg + planche.png
```

Environnement : `tools/maia3-spike/mlenv` (numpy, Pillow) + `opencv-python-headless<5` (la version 5 n'a plus les
cascades de Haar). `<dossier>/players.txt` : un joueur par ligne, tel que l'écrit le recueil (« Rubinstein, Akiba »).

`sources.json` garde pour chaque portrait la photo, sa licence, son auteur et sa date. 44 photos sont dans le domaine
public ou en CC0 ; les autres (CC BY, CC BY-SA) sont créditées nommément dans l'écran Licences des deux apps, et un
portrait tiré d'une photo CC BY-SA est diffusé sous la même licence. Retirer un portrait : supprimer son `.jpg` —
l'app retombe sur les initiales.
