<p align="center">
  <img src="docs/images/banner.jpg" alt="RE2R PS5 Co-op: dos jugadores, un sillón, pantalla dividida">
</p>

<p align="center">
  <b>Co-op local en pantalla dividida para el remake de Resident Evil 2, nativo en PS5.</b><br>
  Una consola, dos controles, sin PC en el medio.
</p>

<p align="center"><a href="README.md">English</a></p>

---

Como en los viejos tiempos: alguien viene a casa, agarra el segundo control y se suma. El jugador 1 juega la campaña de siempre, el jugador 2 entra como HUNK, o con otro personaje elegido en el menú, con su propia cámara, armas e inventario, y la pantalla se parte en dos.

<p align="center">
  <img src="docs/images/split-screen.webp" width="880" alt="Pantalla dividida capturada en PS5: Leon a la izquierda, HUNK a la derecha">
  <br><sub>Capturado en una PS5 Pro. Brillo aumentado para que se vea mejor.</sub>
</p>

## Qué es

El modo cooperativo es obra de **Shopcreeper01**: el mod de PC [**Local Couch Co-op**](https://www.nexusmods.com/residentevil22019/mods/2938), escrito en Lua para [REFramework](https://github.com/praydog/REFramework), que no existe en PS5.

Este repositorio aporta lo que faltaba: un **entorno propio para PS5** que se carga dentro del juego, incluye Lua y ofrece las partes de la API de REFramework que usa el mod.

> [!IMPORTANT]
> El mod **no está incluido** y este proyecto no está afiliado a su autor. Descargalo de su [página oficial](https://www.nexusmods.com/residentevil22019/mods/2938) y respetá sus permisos. Tampoco se incluyen archivos del juego.

## Requisitos

- Una PS5 que ya pueda ejecutar payloads ELF. Probado en PS5 Pro con firmware 14.23. También funcionó en consolas con firmware 14.40.
- Resident Evil 2 de PS5, `PPSA04288`, en una de las dos versiones compatibles: la de **80165 tipos**, o la de **80240 tipos** (01.000.003), incluida desde la 0.9.2 y confirmada en consola en una sesión corta. Con cualquier otra, el programa avisa y no modifica nada.
- El mod [Local Couch Co-op](https://www.nexusmods.com/residentevil22019/mods/2938) **1.6.1**.
- Dos controles, cada uno con un usuario distinto. Puede ser un invitado.

## Cómo se usa

1. Bajá `re2lua.elf` de [Releases](../../releases) o [compilalo](docs/building.md).
2. Copiá `re2coop_check.lua` y `re2coop_main.lua`, de la carpeta `reframework/autorun` del mod, a `/data/re2core/mod/` en la consola.
3. Abrí el juego con los dos controles prendidos y quedate en el menú principal.
4. Mandá `re2lua.elf` a tu cargador de ELF, normalmente en el puerto 9021.
5. Esperá el aviso **"Mod ready"** y cargá una partida.
6. En el control 2, mantené apretado el **panel táctil** y apretá **Options**.

Los pasos 3 a 6 se repiten cada vez que abrís el juego.

## Controles

| Acción | Quién | Botones |
|---|---|---|
| Entrar a la partida / salir | Jugador 2 | Mantener **panel táctil** y apretar **Options** |
| Menú co-op | Cualquiera | Mantener **L3 + R3** un segundo |
| Cambiar de pestaña / cerrar | Cualquiera | **L1 / R1** / **Círculo** |
| Menú del jugador 2 | Jugador 2 | **Options** |
| Inventario | Jugador 2 | **Triángulo** |
| Traer al jugador 2 junto al jugador 1 | Jugador 2 | Tocar **L3 + R3** |

Desde la versión 0.9.3, los avisos que muestra la consola mientras el mod trabaja se apagan en el menú co-op, en **Screen > Debug messages**. Los problemas se avisan siempre.

## Estado

Es experimental. Se puede jugar, pero **usá una partida que no te importe perder**. El detalle de qué está probado está en el [README en inglés](README.md#status).

Si algo falla, el registro queda en `/data/re2core/re2lua.txt`.

## Licencia

[GPL-3.0](LICENSE). Los componentes de terceros están en [THIRD_PARTY.md](THIRD_PARTY.md). Proyecto de fans no oficial, sin relación con Capcom ni con Sony Interactive Entertainment. Se usa bajo tu propia responsabilidad.
