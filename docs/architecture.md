# Arquitectura

## Tres piezas separadas

| Pieza | Repo | Responsabilidad |
| --- | --- | --- |
| OpenMausBot | `milind-soni/OpenMausBot` | El producto. Código, imagen, instalador oficial. |
| OMB-Propio-Merkle | `pepeneif/OMB-Propio-Merkle` | Nuestro build con parches de UI para alfa y beta. Bitácora de parches. |
| MiniMausBot | `pepeneif/MiniMausBot` | Empaquetado para VPS chico. No contiene código del servidor. |

MiniMausBot nunca escribe en los otros dos. Consume una imagen publicada y un
instalador publicado; si cualquiera cambia de forma incompatible, se fija otra
versión en `VERSION`.

## Flujo de instalación

1. `install.sh` revisa sistema, arquitectura, RAM, disco y puertos.
2. Si hay menos de 4 GB de RAM y no hay swap, crea `/swapfile` de 2 GB.
3. Descarga `deploy/install.sh` de OpenMausBot.
4. Lo ejecuta con `OMB_INSTALL_IMAGE` (la imagen fijada) y `OMB_INSTALL_DIR=/opt/minimausbot`.
5. El instalador oficial escribe `docker-compose.yml`, `Caddyfile` y `.env`, levanta Caddy con TLS y el servidor en loopback.
6. Imprime el comando de pairing.

## Por qué no se copia el instalador

Son ~1,200 líneas con verificaciones de TLS, sockets Unix, AppArmor y volúmenes.
Copiarlo garantiza divergencia y bugs de autenticación. Delegar mantiene el
contrato de seguridad de OpenMausBot y deja a MiniMausBot solo la parte que le
toca: requisitos, swap y valores por defecto.

## Aislamiento

- Directorio: `/opt/minimausbot`
- Proyecto Compose: el nombre del directorio, `minimausbot`
- Volumen: `minimausbot_data`
- Puertos: 80/443 los toma Caddy; el servidor escucha en un socket local.

Una instalación de OMB-Propio-Merkle en el mismo servidor no comparte ninguno de
esos nombres, pero sí competiría por los puertos 80/443. El instalador lo detecta
y se detiene.
