<p align="center"><img src="assets/icon.png" width="160" alt="Sonorama"></p>
<h1 align="center">Sonorama</h1>
<p align="center">El volum de cada app, per separat.</p>
<p align="center"><a href="README.md">English</a></p>

<p align="center"><a href="https://buy.stripe.com/eVq28qdPi7Mh9o56DX24000"><img src="assets/coffee.ca.svg" width="278" alt="Convida'ns a un cafè"></a></p>

<p align="center"><img src="assets/ca/menu.png" width="440" alt="Les apps com a esferes, cadascuna amb el seu volum"></p>

App nativa per a la barra de menús del Mac. En català, castellà, anglès, francès, alemany i japonès: segueix l'idioma del Mac. Al menú Idioma de l'app en pots triar un altre.

## Com funciona

- Cada app que sona és una esfera: com més forta, més grossa i més vermella.
- **Arrossega-la** amunt o avall per canviar-ne el volum. **Clica-la** per silenciar-la.
- Sonorama recorda el volum de cada app.
- **Torna-ho tot al 100 %** ho deixa com si res.

## Per què demana permís

La primera vegada que canviïs un volum, macOS demanarà permís per gravar l'àudio del sistema. Cal per sentir l'app i tornar-la a emetre al volum que vols.

- No desa ni envia cap so, i l'única connexió que fa és aquesta: quan l'obres o hi tornes, i cada hora mentre és oberta, pregunta a GitHub si hi ha una versió nova, sense enviar res sobre tu, i ho pots desactivar al menú de l'app.
- Les apps que no toques no passen per Sonorama.
- En sortir, tot torna a sonar com abans.

## Instal·lar

**[Descarrega Sonorama](https://github.com/Brothapps/sonorama/releases/latest/download/Sonorama.dmg)**, obre el fitxer i arrossega Sonorama a Aplicacions. Cal macOS 14.4 o posterior, i va tant amb Apple Silicon com amb Intel. Està signada i revisada per Apple.

### Compila-la tu

Es fa amb una sola ordre. Cal macOS 14.4 o posterior i les eines de Swift (`xcode-select --install`).

```bash
git clone https://github.com/Brothapps/sonorama.git
cd sonorama
./build.sh          # crea dist/Sonorama.app
```

Després, arrossega `dist/Sonorama.app` a Aplicacions.

## Desenvolupament

```bash
A=dist/Sonorama.app/Contents/MacOS/Sonorama
$A --selftest /tmp   # apps de mentida, no toca cap so
$A --list            # què veu ara mateix
```

## Altres apps de la família

- [Panorama](https://github.com/Brothapps/panorama): el teu disc com un món que pots sobrevolar
- [Cosmorama](https://github.com/Brothapps/cosmorama): allibera el que deixen les eines de desenvolupament
- [Diorama](https://github.com/Brothapps/diorama): l'Escriptori net amb un clic
- [Botview](https://github.com/Brothapps/botview): què fan els teus agents de programació

## Col·laborar

S'accepten incidències i pull requests.

## Llicència

[MIT](LICENSE)
