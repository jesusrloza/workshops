# Soluciones · 00b

**1. Contar líneas**

```console
$ grep -c nologin /etc/passwd
40
$ grep nologin /etc/passwd | wc -l
40
```

Las dos valen: `grep -c` cuenta él solo; la segunda filtra y luego cuenta con una tubería.

**2. Variable con la salida de un comando**

```console
$ n=$(ls /etc | wc -l)
$ echo "En /etc hay $n archivos"
En /etc hay 230 archivos
```

Comillas **dobles**: queremos que la shell sustituya `$n`. Con simples imprimiría `En /etc hay $n archivos`.

**3. Existe o no existe**

```console
$ test -f /etc/hostname && echo existe || echo "no existe"
existe
$ [ -f /etc/noexiste ] && echo existe || echo "no existe"
no existe
```

`test -f` (o su forma corta `[ -f … ]`, con espacios obligatorios junto a los corchetes) sale con 0 si el archivo existe. `-d` comprueba carpetas.

**4. Predicción**

```console
$ y=1
$ sh -c "echo [$y]"
[1]
$ sh -c 'echo [$y]'
[]
```

En la primera, **tu** shell sustituye `$y` antes de lanzar `sh`. En la segunda, `sh` recibe `$y` literal y busca una variable `y`… que no tiene: las variables de tu shell **no** pasan a los programas que lanzas, salvo que las exportes:

```console
$ export y
$ sh -c 'echo [$y]'
[1]
```

Lo mismo pasa con los contenedores: no ven las variables de tu shell, hay que pasárselas con `-e` (ejercicio 05).

**5. Solo IDs**

```console
$ podman images --help | grep -i -- -q
  -q, --quiet                Display only image IDs
$ podman images -q
```

`-q` existe en `podman ps`, `images`, `volume ls`, `pod ps`… Combinado con `xargs` sirve para borrar en bloque, como hace `scripts/cleanup.sh`: `podman ps -aq --filter name='^lab-' | xargs -r podman rm -f`.
