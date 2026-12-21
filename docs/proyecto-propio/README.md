# Proyecto Firebase propio para GluControl (preparado, sin migrar)

Hoy GluControl comparte proyecto Firebase con las apps de cocina
(`comparaprecio-a1191`). Los datos de salud deben vivir en un proyecto
propio, como Organizario. Nada de esto se ha ejecutado todavía: la
migración se hace con Jose delante y verificando antes de cambiar la app.

## Pasos cuando se haga

1. En la consola de Firebase, crear un proyecto nuevo solo para GluControl
   (plan Spark basta; sin facturación vinculada).
2. Activar Authentication → correo/contraseña y crear la cuenta de Jose.
3. Crear Firestore en modo producción y publicar `firestore.rules` de esta
   carpeta (datos propios, resto cerrado).
4. Registrar la app Android (`com.joseluengo.glucontrol`) y la de Windows y
   generar la configuración con FlutterFire en una rama de prueba.
5. Exportar la copia JSON desde la app actual (Ajustes → Copia completa),
   entrar en la versión de prueba con la cuenta nueva e importar la copia.
6. Verificar en móvil y PC que están todos los registros (lecturas,
   medicación, citas, informes) antes de fusionar el cambio de proyecto.
7. Solo entonces desplegar la app apuntando al proyecto nuevo. Los datos del
   proyecto de cocina se borran después, con confirmación de Jose, cuando la
   versión nueva lleve unos días funcionando.

## Mientras tanto

- En el proyecto compartido, la colección `glucontrol/{uid}` debe seguir
  protegida por la regla de datos propios indicada en el README principal.
  Conviene verificarla en la consola (Firestore → Reglas).
- El repo de GitHub debería pasar a privado (Settings → General → Danger
  Zone → Change visibility), con el sí de Jose: es una app de salud.
