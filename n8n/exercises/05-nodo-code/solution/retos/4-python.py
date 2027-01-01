# Lo mismo que calcular-vencimiento.js, en Python (Run Once for All Items).
# Python solo ve sus items (_items): el nodo anterior les añade plazo_dias e inhabiles.
from datetime import date, timedelta

def suma_dias_habiles(fecha, dias, inhabiles):
    d = date.fromisoformat(fecha)
    while dias > 0:
        d += timedelta(days=1)
        if d.weekday() < 5 and d.isoformat() not in inhabiles:  # 5 y 6: sábado y domingo
            dias -= 1
    return d.isoformat()

salida = []
for item in _items:
    s = item["json"]
    salida.append({"json": {
        "folio": s["folio"],
        "area": s["area"],
        "fecha": s["fecha"],
        "plazo_dias": s["plazo_dias"],
        "vence": suma_dias_habiles(s["fecha"], s["plazo_dias"], set(s["inhabiles"])),
    }})
return salida
