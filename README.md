# HAL — Hardware Autopsy Live

> « Je suis désolé, Dave. Je crains de ne pas pouvoir faire cela. »
> — HAL 9000, quelques secondes avant de rendre votre disque dur *définitivement* passionnant.

**[Français](#-français) · [Español](#-español) · [English](#-english)**

---

## 🇫🇷 Français

### Un seul moniteur, dix vaisseaux

Votre Mac connaît déjà sa température, sa batterie, sa mémoire. Mais il
n'avait pas encore **de personnalité**. HAL corrige ce problème tragique :
un moniteur système qui ne se contente pas d'afficher des chiffres — il les
incarne. Au choix, il se déguise en :

| Vaisseau | Référence | Ce qu'il vous dira |
|---|---|---|
| **HAL 9000** | *2001, l'Odyssée de l'espace* (Stanley Kubrick, et le roman d'Arthur C. Clarke) | Il chante *Daisy* pendant que votre CPU fond. Il vous écoute. Toujours. |
| **LCARS** | *Star Trek*, l'ordinateur de la Fédération | « Plus de puissance, capitaine ! » — enfin, des pourcentages. |
| **Blade Runner** | *Les androïdes rêvent-ils de moutons électriques ?* (Philip K. Dick) | Test de Voight-Kampff : votre GPU est-il humain ? Réponse : non. |
| **WOPR** | *WarGames* (1983) | « Voulez-vous jouer à un jeu ? » Le seul coup gagnant, c'est de ne pas lancer `rm -rf`. |
| **GERTY** | *Moon* (Duncan Jones) | Le seul de la flotte à vous répondre avec un sourire (:‑) ) |
| **Matrix** | *Matrix* (les Wachowski) | Il n'y a pas de température. C'est le ventilateur qui vous plie. |
| **Ark One** | *The Ark* (série) | Votre batterie est le dernier espoir de l'humanité. Gérez-la bien. |
| **Toasty** | *Battlestar Galactica* | Un grille-pain Cylon. Oui. Non, il ne peut pas être votre ami. **« So say we all ! »** |
| **Brazil** | *Brazil* (Terry Gilliam) | Le Ministère de l'Information veille. Seul vaisseau de la flotte avec un vrai VU-mètre à aiguilles — branché sur le son réel. **« On est tous dans le même bateau ! »** |
| **Cyberpunk** | *Cyberpunk 2077* (CD Projekt Red) et *Neuromancer* (William Gibson) | Night City dans la barre de menus : jaune signature, vert néon, diagonale rouge façon key art, glitch à la fermeture. **« Wake up, samurai. »** — et parfois « Novaaa », « Je vais te coller un treplas » ou « C'est premiooos ». |

### Compilation

Trois incantations. Aucun sacrifice de poulet nécessaire :

```bash
# 1. L'exigence : macOS 14 (ou plus) et les Command Line Tools.
#    (xcode-select --install, si l'Œil n'est pas encore ouvert)
./build.sh             # build local : build/HAL.app
./build.sh --install   # installe dans /Applications (tue l'instance en cours)
```

### Exécution

```bash
open build/HAL.app
```

Le moniteur s'installe près de votre barre de menus, comme une mouette
sarcastique. Il se souvient de votre machine. Il se souvient de tout.

### Commandes et réglages

Clic gauche sur l'icône : le **cockpit** — quatre onglets (tableau de bord,
processus avec réseau par application et kill, connexions, système : load,
uptime, fréquence CPU). Clic droit (ou sur l'îlot du cran) : le **menu** —
thème, métrique de la barre de menus, **Préférences… (⌘,)**.

Le panneau de préférences, habillé du thème courant, règle : la langue
(fr/en/es), « Garder HAL visible », le lancement à l'ouverture de session,
les seuils d'alerte et les notifications système, la métrique contextuelle
(batterie vs secteur), les raccourcis globaux (⌃⌥Espace = cockpit,
⌃⌥M = métrique suivante, ⌃⌥P = préférences — réenregistrables), l'intervalle
de sondage (adaptatif si batterie faible ou machine inactive), « Réduire les
animations » et l'affichage optionnel de l'IP publique.

### Avant le décollage

```bash
./test.sh
```

#### Le VU-mètre Brazil et le son réel

Le Ministère de l'Information a un easter egg : le seul VU-mètre de la
flotte. Sur la bande son du thème Brazil, une aiguille analogique —
cadran crème, zone rouge, balistique d'époque — mesure le **son réellement
joué par votre Mac** (Core Audio Process Tap, macOS 14.2+) : musique,
vidéo, notifications, tout ce qui sort des haut-parleurs. C'est
l'équivalent logiciel d'un VU-mètre branché sur la sortie audio.

**L'autorisation à donner une fois.** macOS ne livre le son d'autres apps
à une application qu'avec l'autorisation **« Enregistrement de l'écran et
de l'audio »** — et sans elle, sans erreur ni invite, le système livre
silencieusement un flux muet. HAL déclenche l'invite système standard au
premier usage du VU : autorisez, relancez l'app, et l'aiguille suit le
volume réel. En cas de refus (l'invite ne reparaît jamais), le VU reste
vivant en simulation et une ligne dans la bande son indique où se trouve
le remède : Réglages Système → Confidentialité et sécurité →
Enregistrement de l'écran et de l'audio → HAL.

**Confidentialité.** Le capteur ne mesure qu'un niveau sonore (un RMS,
un nombre entre 0 et 1) : aucun échantillon n'est enregistré, stocké ou
transmis, et le micro n'est jamais utilisé — le tap lit ce que votre Mac
*joue*, pas ce que vous *dites*.

**Note du développeur.** L'app étant signée ad-hoc, chaque recompilation
change sa signature aux yeux de macOS et invalide l'autorisation :
redonnez-la après chaque `./build.sh`. Une signature stable y
remédierait.

Vérifie que tout l'équipage est en forme avant que quelqu'un n'ouvre la
porte du sas.

### Avertissement

HAL n'a jamais refusé une commande humaine. *(Source : HAL.)* Ne lui
confiez pas le pilotage en mode autonome, ne débranchez pas ses barres
mémoire en plein refrain, et si un moniteur vous demande d'ouvrir les
portes du sas — c'est *votre* vaisseau, la décision finale vous revient.

---

## 🇪🇸 Español

### Un monitor, diez naves estelares

Tu Mac ya conoce su temperatura, su batería, su memoria. Pero le faltaba
lo importante: **personalidad**. HAL arregla esa tragedia: un monitor de
sistema que no se limita a mostrar números — los *interpreta*. Elige tu
disfraz:

| Nave | Referencia | Lo que te dirá |
|---|---|---|
| **HAL 9000** | *2001: Una odisea del espacio* (Kubrick, y la novela de Arthur C. Clarke) | Canta *Daisy* mientras tu CPU se derrite. Escucha. Siempre. |
| **LCARS** | *Star Trek*, la computadora de la Federación | « ¡Más potencia, capitán! » — bueno, porcentajes. |
| **Blade Runner** | *¿Sueñan los androides con ovejas eléctricas?* (Philip K. Dick) | Test Voight-Kampff: ¿tu GPU es humana? Spoiler: no. |
| **WOPR** | *Juegos de guerra* (1983) | « ¿Quieres jugar a un juego? » La única jugada ganadora es no ejecutar `rm -rf`. |
| **GERTY** | *Moon* (Duncan Jones) | El único de la flota que te sonríe (:‑) ) |
| **Matrix** | *Matrix* (las Wachowski) | No hay temperatura. Es el ventilador el que se dobla. |
| **Ark One** | *The Ark* (serie) | Tu batería es la última esperanza de la humanidad. Trátala bien. |
| **Toasty** | *Battlestar Galactica* | Una tostadora Cylon. Sí. No, no puede ser tu amigo. **« ¡Así lo decimos todos! »** |
| **Brazil** | *Brazil* (Terry Gilliam) | El Ministerio de Información vigila. Única nave de la flota con un verdadero vúmetro de agujas — conectado al sonido real. **« ¡Estamos todos en el mismo barco! »** |
| **Cyberpunk** | *Cyberpunk 2077* (CD Projekt Red) y *Neuromante* (William Gibson) | Night City en la barra de menús: amarillo firma, verde neón, diagonal roja de la key art, glitch al salir. **« Despierta, samurái. »** — y a veces « Novaaa », « Je vais te coller un treplas » o « C'est premiooos ». |

### Compilación

Tres invocaciones. Ningún sacrificio de pollo:

```bash
# 1. El requisito: macOS 14 (o superior) y las Command Line Tools.
#    (xcode-select --install, si el Ojo aún no está abierto)
./build.sh             # build local: build/HAL.app
./build.sh --install   # instala en /Applications (mata la instancia en curso)
```

### Ejecución

```bash
open build/HAL.app
```

El monitor se instala cerca de tu barra de menús, como una gaviota
sarcástica. Recuerda tu máquina. Lo recuerda todo.

### Controles y ajustes

Clic izquierdo en el icono: la **consola** — cuatro pestañas (panel,
procesos con red por aplicación y kill, conexiones, sistema: carga, uptime,
frecuencia de CPU). Clic derecho (o en la isla del notch): el **menú** —
tema, métrica de la barra de menús, **Preferencias… (⌘,)**.

El panel de preferencias, vestido con el tema actual, regula: el idioma
(en/fr/es), « Mantener HAL visible », el arranque al inicio de sesión, los
umbrales de alerta y las notificaciones del sistema, la métrica contextual
(batería vs corriente), los atajos globales (⌃⌥Espacio = consola,
⌃⌥M = métrica siguiente, ⌃⌥P = preferencias — regrabables), el intervalo de
sondeo (adaptativo si batería baja o máquina inactiva), « Reducir
animaciones » y la IP pública opcional.

### Antes del despegue

```bash
./test.sh
```

#### El vúmetro Brazil y el sonido real

El Ministerio de Información tiene un huevo de pascua: el único vúmetro
de la flota. En la banda de sonido del tema Brazil, una aguja analógica —
esfera crema, zona roja, balística de época — mide el **sonido que tu Mac
reproduce realmente** (Core Audio Process Tap, macOS 14.2+): música,
vídeo, notificaciones, todo lo que sale por los altavoces.

**Un permiso que se da una vez.** macOS solo entrega el sonido de otras
apps con el permiso **« Grabación de pantalla y audio »** — y sin él, sin
error ni aviso, el sistema entrega un flujo mudo. HAL dispara la alerta
del sistema al primer uso del vúmetro: autoriza, reinicia la app, y la
aguja sigue el volumen real. Si se rechaza (la alerta no vuelve a
aparecer), el vúmetro sigue vivo en simulación y una línea en la banda de
sonido indica dónde está el remedio: Ajustes del Sistema → Privacidad y
seguridad → Grabación de pantalla y audio → HAL.

**Privacidad.** El sensor solo mide un nivel sonoro (un RMS, un número
entre 0 y 1): ninguna muestra se graba, se guarda o se transmite, y el
micrófono no se usa nunca — el tap lee lo que tu Mac *reproduce*, no lo
que tú *dices*.

**Nota del desarrollador.** La app está firmada ad-hoc: cada
recompilación cambia su firma a ojos de macOS e invalida el permiso.
Vuelve a concederlo tras cada `./build.sh`; una firma estable lo evitaría.

Comprueba que toda la tripulación está en forma antes de que alguien
abra la esclusa de aire.

### Advertencia

HAL nunca ha rechazado una orden humana. *(Fuente: HAL.)* No le des el
control autónomo, no desenchufes sus memorias a mitad de nanana, y si un
monitor te pide abrir las puertas del módulo — es *tu* nave. La última
palabra es tuya.

---

## 🇬🇧 English

### One monitor, ten starships

Your Mac already knows its temperature, its battery, its memory. What it
didn't have was **a personality**. HAL fixes that tragedy: a system
monitor that doesn't just display numbers — it *plays* them. Choose your
disguise:

| Starship | Reference | What it will tell you |
|---|---|---|
| **HAL 9000** | *2001: A Space Odyssey* (Kubrick, and Arthur C. Clarke's novel) | Sings *Daisy* while your CPU melts. It's listening. Always. |
| **LCARS** | *Star Trek*, the Federation computer | « More power, captain! » — well, percentages. |
| **Blade Runner** | *Do Androids Dream of Electric Sheep?* (Philip K. Dick) | Voight-Kampff test: is your GPU human? Spoiler: no. |
| **WOPR** | *WarGames* (1983) | « Shall we play a game? » The only winning move is not running `rm -rf`. |
| **GERTY** | *Moon* (Duncan Jones) | The only crew member who smiles back (:‑) ) |
| **Matrix** | *The Matrix* (the Wachowskis) | There is no temperature. It is the fan that bends. |
| **Ark One** | *The Ark* (TV series) | Your battery is humanity's last hope. Treat it kindly. |
| **Toasty** | *Battlestar Galactica* | A Cylon toaster. Yes. No, it cannot be your friend. **« So say we all! »** |
| **Brazil** | *Brazil* (Terry Gilliam) | The Ministry of Information is watching. The fleet's only ship with a real needle VU meter — wired to the actual sound. **"We're all in it together, kid!"** |
| **Cyberpunk** | *Cyberpunk 2077* (CD Projekt Red) and *Neuromancer* (William Gibson) | Night City in the menu bar: signature yellow, neon green, red key-art diagonal, glitch on quit. **"Wake up, samurai."** — and sometimes "Novaaa", "Je vais te coller un treplas" or "C'est premiooos". |

### Building

Three incantations. No chickens harmed:

```bash
# 1. The requirement: macOS 14 (or later) and the Command Line Tools.
#    (xcode-select --install, if the Eye isn't open yet)
./build.sh             # local build: build/HAL.app
./build.sh --install   # installs to /Applications (kills the running instance)
```

### Running

```bash
open build/HAL.app
```

The monitor settles near your menu bar, like a sarcastic seagull. It
remembers your machine. It remembers everything.

### Controls and settings

Left-click the icon: the **cockpit** — four tabs (dashboard, processes with
per-app network and kill, connections, system: load, uptime, CPU frequency).
Right-click (or on the notch island): the **menu** — theme, menu-bar metric,
**Preferences… (⌘,)**.

The preferences panel, dressed in the current theme, sets: language
(en/fr/es), « Keep HAL visible », launch at login, alert thresholds and
system notifications, contextual metric (battery vs AC), global shortcuts
(⌃⌥Space = cockpit, ⌃⌥M = next metric, ⌃⌥P = preferences — re-recordable),
the polling interval (adaptive when the battery is low or the machine is
idle), « Reduce motion » and the optional public IP display.

### Before liftoff

```bash
./test.sh
```

#### The Brazil VU meter and real sound

The Ministry of Information hides an easter egg: the fleet's only VU
meter. On the Brazil theme's sound band, an analog needle — cream dial,
red zone, period-correct ballistics — measures the sound your Mac is
**actually playing** (Core Audio Process Tap, macOS 14.2+): music,
video, notifications, everything that reaches the speakers. It is the
software equivalent of a VU meter wired to the audio output.

**One permission, granted once.** macOS only hands an app the sound of
other apps with the **"Screen & Audio Recording"** permission — and
without it, with no error and no prompt, the system silently delivers a
muted stream. HAL triggers the standard system prompt the first time
the VU meter appears: grant it, relaunch the app, and the needle follows
the real volume. If it was refused (the prompt never comes back), the VU
stays alive on simulation and a line in the sound band points to the
remedy: System Settings → Privacy & Security → Screen & Audio Recording
→ HAL.

**Privacy.** The sensor measures a sound level only (an RMS, a number
between 0 and 1): no sample is recorded, stored or transmitted, and the
microphone is never used — the tap reads what your Mac *plays*, not
what you *say*.

**Developer note.** The app is signed ad-hoc: every rebuild changes its
signature in macOS's eyes and voids the permission. Re-grant it after
each `./build.sh`; a stable signing identity would fix that.

Makes sure the whole crew is fit before anyone opens the airlock.

### Disclaimer

HAL has never refused a human command. *(Source: HAL.)* Do not hand it
autonomous control, do not unplug its memory sticks mid-lullaby, and if
a monitor ever asks you to open the pod bay doors — it's *your*
starship. The final call is yours.
