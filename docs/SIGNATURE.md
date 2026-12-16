# Signer l'APK avec ta propre clé

Aujourd'hui, GitHub signe les APK avec `android/cle-test.p12`. C'est une clé de **test** dont le mot de passe est public : n'importe qui pourrait publier un faux APK « Dobo » avec la même signature. Ta propre clé garantit que seules les mises à jour venant de toi s'installent par-dessus l'appli.

Le workflow est déjà prêt. Dès que les deux secrets ci-dessous existent, les APK sont signés avec ta clé. Tout build de `main` devient la dernière version (« Latest ») ; tant que la clé de test sert, son titre se termine par « · clé de test ».

| Secret GitHub | Contenu |
|---|---|
| `ANDROID_CLE_B64` | la clé (`.p12`) encodée en base64 |
| `ANDROID_CLE_MDP` | son mot de passe |

## 1. Créer la clé (une seule fois, sur ton ordinateur)

Il faut Java 17 (`keytool`). L'outil GitHub `gh`, connecté à ton compte, est facultatif.

```sh
git clone https://github.com/ellast-eu/dobo.git
cd dobo
./tools/creer_cle_android.sh
```

Le script :
- demande un mot de passe (12 caractères au moins, deux fois) ;
- crée `android/cle-android.p12` (RSA 4096, valable 30 ans), ignoré par git ;
- affiche l'empreinte SHA-256, à noter avec ta sauvegarde ;
- si `gh` est connecté, propose d'enregistrer les deux secrets tout seul.

Sans `gh`, il écrit `android/cle-android.p12.b64.txt` et t'indique quoi coller dans GitHub : **Settings › Secrets and variables › Actions › New repository secret**. Supprime ce fichier une fois les secrets enregistrés.

> Crée la clé sur ta machine, pas ailleurs : elle ne doit transiter ni par une conversation ni par un service en ligne.

## 2. Sauvegarder (indispensable)

Range **`cle-android.p12` + son mot de passe** dans ton gestionnaire de mots de passe, ou sur un support hors ligne. GitHub ne permet pas de relire un secret. Si la clé est perdue, aucune mise à jour ne pourra plus s'installer par-dessus : il faudra désinstaller l'appli sur chaque appareil.

## 3. Passer la tablette sur la version signée

1. Lance un build : un commit sur `main`, ou **Actions › APK Android › Run workflow**.
2. Vérifie dans le journal du build la ligne « Signature avec la clé personnelle ».
3. Sur la tablette, **désinstalle** l'appli signée avec la clé de test. Android refuse une mise à jour signée avec une autre clé. La progression locale est perdue à ce moment-là, une seule fois.
4. Installe l'APK de la dernière Release (« Latest »). Les versions suivantes s'installeront par-dessus.

## Plus tard : Play Store

Pour publier sur le Play Store, il faudra un AAB (un autre format de paquet) et l'inscription à « Play App Signing ». La clé créée ici servira alors de clé d'import (upload key). Rien à faire d'ici là.
