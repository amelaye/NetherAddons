# Règles des créatures et des boss

Toutes sont propres à ce projet : le Radiorat, le Glutox, l'Uranivore et Criticalis viennent du cahier des charges, les autres ont été inventées pour le mod. Principe : **chaque créature pose une question**, et la réponse n'est jamais seulement « taper plus fort ».

Repères : un joueur a 20 PV ; l'épée en diamant fait 8 dégâts toutes les 0,7 s. PV et dégâts sont des valeurs de départ, à régler en jeu.

## Les six boss

PV pour un joueur, plus 50 % par joueur supplémentaire dans l'arène, plafonné à quatre joueurs (× 2,5).
« Minimum » est le temps en frappant sans arrêt à l'épée en diamant. En vrai, compter trois à quatre fois plus.

| Boss | PV | Armure* | Minimum |
|---|---|---|---|
| Dame Vitriol | 320 | 80 | 35 s |
| L'Inachevé | 480 | 70 | 60 s |
| Le Souffleur | 400 | 60 | 58 s |
| Contremaître Zéro | 560 | 60 | 82 s |
| Criticalis | 600 | 65 | 81 s |
| Le Cœur-Roi | 700 | 70 | 88 s |

\* Convention de `mobs_redo` : 100 est normal, plus bas veut dire plus résistant.

## Règles communes
- **Serveur pacifique :** un boss dort jusqu'à ce qu'un joueur le réveille volontairement. Approcher ou visiter ne suffit jamais.
- Toute attaque forte est annoncée par **un son et un signe visuel**, au moins 0,8 s avant.
- Aucune attaque de boss ne tue un joueur en pleine santé en un seul coup.
- Boss et créatures ne détruisent ni les constructions ni les zones protégées.
- Un joueur qui rejoint le combat en cours augmente les PV en proportion, sans soigner le boss.
- Arène vide pendant 30 s : le boss se rendort et le combat repart de zéro.
- Mort en combat : l'inventaire suit les règles du serveur. Rien n'est ajouté.
