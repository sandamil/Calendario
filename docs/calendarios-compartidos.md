# Mis calendarios · Android y PWA

Entra en **Menú → Mis calendarios** e inicia sesión. El icono de usuario de arriba muestra el correo y permite consultar la cuenta o cerrar sesión. Para usar los calendarios nuevos necesitas conexión. La agenda habitual del dispositivo sigue disponible sin red.

1. Pulsa **Nuevo calendario** y crea Personal, Trabajo y Familia. Elige un color para cada uno. Empiezan privados y se guardan en la cuenta.
2. En **Personas y grupos**, pulsa **Invitar persona**. Asigna un nombre que te permita reconocerla y entrega su código por un canal privado. Caduca en 48 horas. Solo la primera cuenta que lo acepte queda vinculada. Si todavía no se ha usado puedes sustituirlo.
3. La otra persona entra con su propia cuenta en **Mis calendarios → Calendarios → Aceptar código personal**. Comprueba con ella los primeros ocho caracteres del ID de su cuenta antes de dar acceso. Si no coinciden, desvincula esa persona y genera otra invitación.
4. Crea los grupos Familia y Trabajo. Abre cada grupo y marca a sus integrantes. Se aplican todos los permisos que ya tenga ese grupo.
5. Abre cada calendario y usa **Gestionar acceso**. Puedes elegir **Puede ver** o **Puede editar** para una persona o un grupo. Editar permite crear, cambiar y eliminar eventos. Solo el propietario gestiona permisos. En **Ver como…** comprueba el resultado de tus permisos.

| Calendario | Tú | Grupo Familia | Grupo Trabajo |
|---|---|---|---|
| Personal | Propietario | Puede ver | Sin asignar |
| Familia | Propietario | Puede editar | Sin asignar |
| Trabajo | Propietario | Sin asignar | Puede ver |

Los permisos se suman. Una persona que pertenece a dos grupos verá lo concedido a ambos. Para retirar el acceso revisa tanto sus permisos individuales como sus grupos y cualquier vínculo anterior. **Mostrar en mi agenda** solo cambia tu dispositivo. Retirar un permiso impide las siguientes consultas al servidor. El contenido ya mostrado puede permanecer en pantalla hasta actualizar. No se pueden retirar copias independientes.

## Turnos y notas

En el día, la semana o la agenda pulsa **Añadir turno** o **Añadir nota**. En el mismo formulario, **Guardar en** ofrece la agenda del dispositivo y los calendarios en línea editables. La agenda local queda seleccionada al abrir. Cambiar de destino conserva el borrador. Pulsa **Añadir** a la derecha para confirmar o la **X** a la izquierda para cerrar.

Los turnos manuales del dispositivo conservan la agrupación «Turnos sueltos» y las reglas de sincronización anteriores. Crear un tipo de turno prepara una plantilla. Para asignarla, selecciónala y pulsa Añadir. Un alta en línea se envía al calendario seleccionado sin insertar otra copia en la agenda local. Si pierdes el acceso, elige otro destino o recupera la conexión. Los recordatorios y categorías locales no se envían. La ubicación escrita es visible para quienes tengan acceso.

### Colores y tipos de turno de una invitación

Al abrir un calendario visible como invitado, se leen los tipos usados por los turnos activos, incluidos los de otros meses. Se reutilizan las plantillas con el mismo título, descripción y horario. Si faltan, se crean localmente con el color recibido y sin activar alarmas. No se duplican los días ni se modifican los permisos. Las plantillas se conservan en el catálogo local al ocultar el calendario o cerrar sesión.

En los calendarios nuevos cada día usa el color enviado, aunque la plantilla local anterior tuviera otro. Si falta un color válido se usa el tipo local o, en su defecto, el color del calendario. Para personalizarlo, edita el color en **Tipos de turno**. El cambio afecta a los turnos que usan esa plantilla en el dispositivo. Si vuelves al color que tenía la plantilla al recibir la invitación, se vuelve a mostrar el color recibido. Editar el evento compartido es una acción diferente y requiere permiso de edición. La sincronización anterior mantiene sus reglas de edición de cuadrantes vinculados.

Para comprobarlo, comparte dos turnos con colores distintos y revisa el mes y la agenda desde una segunda cuenta con permiso de lectura. Actualiza dos veces, verifica que los tipos no se duplican y cambia el color de uno de ellos en el catálogo invitado. La vista del propietario debe conservar su color original.

Los eventos en línea se ven en el mes, la semana y la agenda. Pulsa un evento para consultar o editar. El servidor comprueba la revisión antes de aceptar cambios.

Para llevar un cuadrante existente a un calendario nuevo, abre el calendario de destino y pulsa **Copiar un cuadrante o notas**. Confirma los datos que quieres enviar. Es una copia independiente, con fecha inicial para series y ubicación de texto para notas. Repetir la copia de las mismas claves no reemplaza los cambios del destino. Los recordatorios, la recurrencia, los widgets y las copias JSON locales siguen siendo funciones de la agenda del dispositivo.

La sincronización anterior conserva su vínculo y sus códigos de 12 caracteres. Los miembros antiguos tienen permiso de edición. Retirar un miembro anterior invalida el código antiguo del calendario. El cliente nuevo consulta los permisos al entrar y periódicamente mientras la pantalla está activa. Puedes actualizar manualmente. El acceso a los calendarios nuevos requiere el cliente actualizado.

## Validación técnica

Supabase registró la migración calendar_spaces como 20261227230147. El SQL aprobado inicialmente como 20261227233000 es idéntico. No volver a aplicarlo. Se conservaron los recuentos y las huellas agregadas de las cinco tablas originales, excluyendo la nueva columna de color. No se crearon cuentas ni eventos de prueba en producción.

Desde la raíz del proyecto, ejecutar las pruebas de PostgreSQL aisladas con npm ci --prefix tool/calendar_spaces y node tool/calendar_spaces/run.mjs. Ejecutar flutter test, flutter analyze y flutter build web --release --base-href /Calendario/ seguido de python3 tool/prepare_pwa.py. Antes de distribuir, verificar con cuentas de prueba la recepción de una invitación en otro dispositivo y los cambios de permisos con la app abierta y al reconectar.
