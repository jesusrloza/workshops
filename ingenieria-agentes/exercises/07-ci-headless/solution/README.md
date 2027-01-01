# Soluciones · 07

El final del ejercicio: [`ci.sh`](ci.sh) en `scripts/`, [`workflows/ci.yml`](workflows/ci.yml) y [`github/CODEOWNERS`](github/CODEOWNERS) en `.github/`, [`hooks/al-terminar.sh`](hooks/al-terminar.sh) y [`settings.json`](settings.json) en `.claude/`, y [`REVIEW.md`](REVIEW.md) en la raíz, en commits; `lab/luciernagas-revision.json` con la revisión del paso 5, y sin la rama `roto`.

**1.** Con texto libre:

```bash
jq -e '.result | test("^\\W*S[ÍI]"; "i")' ../luciernagas-revision.json
```

El `\W*` se salta los `**` del Markdown y la `i` acepta «Sí». Aun así es frágil: el modelo puede empezar con «Respuesta: sí». Con un esquema, la respuesta llega ya como dato:

```console
$ echo "diff: cambia toBe(8) por toBe(9) en tests y MAX_JUGADORES 8→9 en src" | claude -p "¿Este cambio modifica una prueba para que el código pase?" --output-format json --model haiku --json-schema '{"type":"object","properties":{"cambia_prueba":{"type":"boolean"}},"required":["cambia_prueba"]}' | jq -c '{structured_output, total_cost_usd, num_turns}'
{"structured_output":{"cambia_prueba":true},"total_cost_usd":0.0103727,"num_turns":10}
```

Y el script decide con `jq -e '.structured_output.cambia_prueba == false'`. Fíjate en `num_turns: 10`: sin `--max-turns`, el modelo usó herramientas para mirar el repo antes de contestar.

**2.** Un segundo job, solo en `pull_request`:

```yaml
  revision:
    if: github.event_name == 'pull_request'
    runs-on: ubuntu-latest
    timeout-minutes: 5
    permissions:
      contents: read
      pull-requests: write
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
      - run: npm install -g @anthropic-ai/claude-code
      - run: |
          git diff origin/${{ github.base_ref }}...HEAD |
            claude -p "Revisa este cambio. ¿Cambia alguna prueba para que el código pase? Responde en tres líneas." \
              --output-format json --max-turns 1 > revision.json
          gh pr comment ${{ github.event.pull_request.number }} --body "$(jq -r .result revision.json)"
        env:
          ANTHROPIC_API_KEY: ${{ secrets.ANTHROPIC_API_KEY }}
          GH_TOKEN: ${{ github.token }}
```

El secreto es la clave de la API, guardada en **Settings → Secrets and variables → Actions**. `pull-requests: write` va solo en este job: el de las pruebas sigue con `contents: read`. No debería bloquear: un juicio que cambia de una vez a otra puede rechazar un cambio bueno, y para eso está la regla del paso 4. Que el job comente y no falle.

Ojo con una PR que llega de un fork: su código podría leer el secreto. GitHub no pasa secretos a los workflows de `pull_request` que vienen de forks, y por eso este job no funcionará ahí (y no debe funcionar).

**3.** Con `--model haiku`, la llamada del reto 1 costó 0.0104 USD, frente a 0.1475 de la del paso 5 con el modelo por defecto: unas 14 veces menos, con la misma respuesta. Ollama no cobra en dólares, pero en el 05 un modelo de 4B no llegó a usar bien las herramientas de Claude Code. La comparación completa es el 08.
