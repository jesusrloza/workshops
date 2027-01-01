# Guía del facilitador

> Para quien imparte el taller: preparación, tiempos y errores típicos.

## Preparación

- **El 10 (IA) necesita unos 7 GB por equipo:** la imagen de Ollama (3,4 GB de descarga, 5 GB en disco) y el modelo `qwen2.5:3b` (1,9 GB). No dejes que se baje en el aula. En un equipo con red, sigue los pasos 1 y 2 del 10 y guarda las dos cosas en una memoria USB:

  ```console
  $ podman save -o ollama-imagen.tar docker.io/ollama/ollama:0.40.22
  $ podman volume export n8n-lab-ollama -o ollama-modelos.tar
  ```

  En cada equipo del aula, antes del 10:

  ```console
  $ podman load -i ollama-imagen.tar
  $ podman volume create n8n-lab-ollama
  $ podman volume import n8n-lab-ollama ollama-modelos.tar
  ```

  Con eso, `podman run … -v n8n-lab-ollama:/root/.ollama …` arranca con el modelo ya puesto, y `ollama list` lo muestra sin red. Sin GPU, cada correo tarda unos 7 s; con menos de 8 GB de RAM, el 10 puede ir muy lento.

## Tiempos

| Ejercicio | Tiempo |
|---|---|
| 01 | … |
