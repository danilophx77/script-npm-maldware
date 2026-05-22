# Safe npm install

Script para Windows que ayuda a instalar paquetes de npm con una postura mas
segura por defecto.

Antes de instalar, revisa metadatos del paquete y luego ejecuta `npm install`
con `--ignore-scripts`, salvo que permitas explicitamente los scripts de ciclo
de vida de npm.

## Uso

Revisar un paquete sin instalarlo:

```powershell
.\safe-npm-install.cmd is-number --dry-run
```

Instalar un paquete bloqueando scripts automaticos:

```powershell
.\safe-npm-install.cmd is-number
```

Permitir scripts cuando confias en el paquete y sabes que los necesita:

```powershell
.\safe-npm-install.cmd esbuild --allow-scripts
```

## Que revisa

- metadatos del paquete en npm
- cantidad de maintainers
- cantidad de dependencias directas
- fecha de publicacion de la version seleccionada
- scripts de ciclo de vida como `preinstall`, `install`, `postinstall` y `prepare`

## Importante

Esto no es un antivirus ni un detector perfecto de malware. Es una barrera para
frenar instalaciones impulsivas, revisar senales de riesgo y bloquear scripts
automaticos por defecto.

Si el script muestra advertencias, conviene revisar el paquete con calma antes
de instalarlo.
