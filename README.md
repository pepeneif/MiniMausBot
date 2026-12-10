# MiniMausBot

MiniMausBot es la puerta de entrada a OpenMausBot para un VPS pequeño: **un comando, un dominio, y queda corriendo**. Es un proyecto de empaquetado, no un fork de trabajo.

- **No** es `OMB-Propio-Merkle` y no lo modifica, no lo actualiza ni comparte nada con él.
- **No** reimplementa el servidor: usa la imagen pública de OpenMausBot, fijada por versión.
- **Sí** revisa el servidor, añade swap, y deja una instalación aislada en su propio directorio y su propio volumen.

## Requisitos

| Recurso | Mínimo | Recomendado |
| --- | --- | --- |
| CPU | 2 vCPU | 2 vCPU |
| RAM | 2 GB | 4 GB |
| Disco | 18 GB libres | 40 GB |
| Sistema | Ubuntu 22.04 / 24.04, x86-64 | igual |
| Red | dominio con registro A al servidor | igual |

Hetzner CX22 (2 vCPU, 4 GB, 40 GB, ~$4.10 al mes) es el caso que se probó. Un droplet de 512 MB **no alcanza**: el servidor solo ya usa ~390 MB antes de trabajar.

## Instalar

```sh
curl -fsSL https://raw.githubusercontent.com/pepeneif/MiniMausBot/main/install.sh \
  | sudo sh -s -- --domain maus.example.com
```

Antes de instalar, sin cambiar nada:

```sh
curl -fsSL https://raw.githubusercontent.com/pepeneif/MiniMausBot/main/install.sh \
  | sudo sh -s -- --check --domain maus.example.com
```

Al terminar, imprime el enlace de primer acceso. Para sacar otro código de emparejamiento:

```sh
cd /opt/minimausbot && sudo docker compose exec omb openmausbot pair --label "First admin"
```

## Actualizar, detener, desinstalar

```sh
# actualizar a la versión fijada en VERSION
curl -fsSL https://raw.githubusercontent.com/pepeneif/MiniMausBot/main/install.sh | sudo sh -s -- --upgrade

# detener sin borrar datos
curl -fsSL https://raw.githubusercontent.com/pepeneif/MiniMausBot/main/install.sh | sudo sh -s -- --uninstall
```

Los datos viven en `/opt/minimausbot/data` y nunca se tocan al actualizar. Para borrar todo: `sudo rm -rf /opt/minimausbot` (con el servicio detenido).

## Qué cambia respecto al OpenMausBot completo

- Instalador más corto y con menos requisitos: 2 GB de RAM en vez de 4 GB obligatorios.
- Un directorio propio (`/opt/minimausbot`), un proyecto de Compose propio y un volumen propio: nunca choca con una instalación existente.
- Swap automática cuando la RAM es menor a 4 GB.

Lo que **todavía no** hace y está en el plan:

- Imagen propia con solo español e inglés (hoy instala la imagen pública con todos los idiomas).
- Quitar la vista de Organizaciones.
- Banderas `--with-browser` y `--with-codex` para no bajar lo que el usuario nuevo no usa.

## Versión

La versión instalada está fijada en [`VERSION`](VERSION). Cambiar ese archivo es cambiar de versión para todas las instalaciones nuevas.

### Imagen propia de Merkle

Hoy MiniMausBot instala la imagen pública de OpenMausBot. Para instalar en su lugar
el build de `OMB-Propio-Merkle` (`v0.1.200-cos-r3`, con nuestros parches de UI) hace falta
publicarlo una vez en GHCR con un token que tenga el permiso `write:packages`:

```sh
docker login ghcr.io -u pepeneif        # token con write:packages
./publish-image.sh openmausbot:v0.1.200-cos-r3 v0.1.200-merk
```

Después, cada instalación lo usa con una variable:

```sh
MINIMAUSBOT_IMAGE=ghcr.io/pepeneif/minimausbot:v0.1.200-merk \
  sudo -E sh install.sh --domain maus.example.com
```

El token actual de GitHub no tiene `write:packages`, así que el push se rechaza con
`permission_denied`. Es el único paso pendiente para que la imagen por defecto sea la nuestra.

## Licencia y atribución

El instalador delega en `deploy/install.sh` de [OpenMausBot](https://github.com/milind-soni/OpenMausBot), Apache-2.0. Ver [`NOTICE`](NOTICE).
