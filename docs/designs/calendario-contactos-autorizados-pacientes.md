# Design: Contactos autorizados por número (multi-paciente) + separación EPS/modalidad

Generado via conversación + `/plan-eng-review` (gstack) on 2026-11-29
Revisado por Codex (consult) + un segundo agente independiente el mismo día — ver
**Revisión externa** más abajo. Plan reescrito tras esa revisión.
Actualizado 2026-11-30: flujo de agendamiento particular detallado paso a paso
por el usuario (especialidad → modalidad → cálculo de horarios → confirmación),
ver "Flujo de agendamiento completo" y el Addendum de pago anticipado.
Branch: calendario
Repo: Proyectoscol/procol-chat
Status: DRAFT v3 — pendiente de aprobación antes de construir

## Problem Statement

Hoy, en Chatwoot, **un número de WhatsApp = un Contact = un paciente**, 1 a 1. Esa
resolución vive en `Twilio::IncomingMessageService#set_contact`
(`app/services/twilio/incoming_message_service.rb:120-128`): el `source_id` del
`ContactInbox` es literalmente el teléfono normalizado, así que cada número nuevo
que escribe crea (o encuentra) exactamente un `Contact`.

Esto no corresponde a la realidad del negocio: en un núcleo familiar, una sola
persona suele tener "el número de la familia" y desde ahí gestiona citas para el
papá, la mamá, los hijos. Hoy eso obliga a:

- Crear un Contact distinto por cada paciente aunque todos escriban desde el
  mismo teléfono (imposible — Chatwoot solo permite un Contact por ContactInbox
  en esa bandeja), **o**
- Mezclar los datos de varias personas en un solo Contact (lo que pasa hoy en la
  práctica, de forma informal, sin ningún control).

Además, el campo `secondary_phone_number` (`contact.rb`, migración
`20261112100003_add_document_fields_to_contacts.rb`) ya reconoce que un paciente
puede tener dos teléfonos, pero no tiene ningún comportamiento: no es un
`ContactInbox` real, no se usa para identificar al paciente si ese número escribe
por su cuenta, y si ese número secundario SÍ ha escrito alguna vez, Chatwoot ya le
creó su propio Contact separado — dos registros sueltos para la misma persona,
sin saberlo.

Separado pero relacionado: el módulo no distingue **EPS de afiliación** (dato fijo
del paciente, obligatorio por ley en Colombia incluso si la cita se paga distinto)
de **modalidad de la cita** (particular / EPS directa / plan complementario /
póliza / carné Previsora). Hoy `Calendario::Payer#kind` representa la modalidad,
pero cada fila de `Payer` es "un nombre + una modalidad" pegados (ej. "Sanitas"
kind=`eps`), así que un paciente particular afiliado a Sanitas no tiene dónde
guardar "Sanitas" — su `payer` es "Particular".

## Demand Evidence

- Texto del usuario (`espacio-trabajo/eps_ejemplos_de_chat/tarea_idea.txt`): "hay
  números que tienen varias cédulas asignadas... a su vez también sus cédulas
  pueden tener varios números", "cuando esos números escriban, el bot de
  bienvenida indique: tus gestiones son para este contacto, si no, me pregunta
  para qué contacto es".
- Dos exports reales de WhatsApp (EPS Sanitas e IDIME) muestran el patrón exacto a
  imitar:
  - **EPS Sanitas** (`_extracted/sanitas/_chat.txt:267-271`): el bot pregunta
    *"¿La gestión que deseas realizar es para **Camilo Castillo Suescun**?"*
    con botones Sí/No. Al responder "No", pide tipo+número de documento en dos
    pasos (`_chat.txt:272-282`) y si no encuentra el dato, informa que no es
    válido (`_chat.txt:276`) — nunca crea nada sobre la marcha ahí.
  - **IDIME** (`_extracted/idime/_chat.txt:31-54`): pide **tipo de documento**
    como lista de botones (Cédula/TI/CE/Registro Civil/Pasaporte/...) y LUEGO el
    número en un paso separado — nunca como un solo campo "CC 123456" — y
    después muestra los datos encontrados pidiendo confirmación ("¿Tus datos son
    correctos? Sí/No") antes de continuar.

## Revisión externa (Codex consult + agente independiente, 2026-11-29)

Antes de construir nada, el borrador v1 de este plan se mandó a revisar por dos
fuentes independientes: Codex (`/codex` consult, modelo `gpt-6-astra`, effort
medium) y un segundo agente general-purpose sin visibilidad del output de Codex.
Ambos leyeron el código real (no solo este documento) y convergieron,
independientemente, en los mismos problemas P0 — eso les da peso real, no es una
sola opinión repetida dos veces.

**Convergencia (ambos lo encontraron por separado):**

1. El inventario de "qué hay que migrar a `patient_id`" estaba incompleto: faltan
   `Calendario::ContactSessionCredit` y `Calendario::WaitlistEntry` (créditos de
   sesión y lista de espera), que hoy son `belongs_to :contact` — si no se
   migran, el caso de uso central del plan (papá y mamá comparten número) queda
   roto exactamente donde más importa: un cupo de control o de lista de espera
   ganado por uno se le atribuye al otro.
2. `payer_id` (modalidad de la cita) no puede vivir en `Patient` — un mismo
   paciente puede tener una cita EPS y otra particular al mismo tiempo, y
   `Appointment#price` ya lee el payer en el momento de la cita, no un dato fijo
   de la persona. **Corrección: `payer_id` se mueve a `Appointment`, no a
   `Patient`.** Solo `eps_affiliation_payer_id` (afiliación legal, fija)
   permanece en `Patient`.
3. `BotSession` no tenía ningún campo para fijar "este es el paciente de esta
   sesión" — "usa ese Patient para el resto" no era un contrato real, solo una
   frase en el diagrama.
4. Construir la resolución de paciente como un paso previo y separado,
   fuera del motor existente (`Calendario::WelcomeBotFlowRunner`/`BotSession`),
   reinventa de cero reintentos, detección de respuesta vieja (`stale_reply?`),
   cadencia de recordatorio/escalamiento, y los guards de producción ya
   probados (exclusión por tag, `skip_welcome_bot`, `historical_import`,
   `responding_to_agent?`, `already_handled_today?`) — todos documentados con
   comentarios de "bug real en producción" en el código actual. **Corrección:
   la resolución de paciente se modela como pasos nuevos dentro del mismo
   `BotSession`/`WelcomeBotFlowRunner`, no como un motor paralelo.**
5. Conocer un número de documento prueba identidad, no prueba autorización —
   alguien con la cédula de otra persona (ex-cónyuge, vecino) podría ganar
   acceso a sus citas. Resuelto con el usuario como **D4** (ver Decisiones).
6. El límite de 3 botones de WhatsApp/Twilio afecta también a los 7 tipos de
   documento, no solo a la lista de pacientes — el plan v1 solo lo mencionaba
   para el segundo caso.

**Hallazgos solo del agente independiente (no mencionados por Codex), adoptados
igual por ser verificables en el código:**

- Falta el patrón `*_belongs_to_account` (ya usado en `Contact`, `Appointment`,
  `WaitlistEntry` existentes) en la tabla puente nueva — sin esa validación
  explícita, nada impide una fila `(contact_id, patient_id)` cruzando cuentas
  distintas aunque las FKs apunten a tablas correctas.
- El chequeo de doble-reserva de horario (`AppointmentWarningsFinder`) sigue
  siendo por `contact_id`/teléfono — dos citas del MISMO paciente agendadas
  desde dos números autorizados distintos no se detectarían como conflicto.
- Creación eager de `Patient` (con documento obligatorio) para cualquier número
  nuevo añade fricción real a quien solo preguntaba precio y nunca agenda — un
  patrón de abandono ya documentado como común en el otro plan de bienvenida.

**Hallazgos solo de Codex (no mencionados por el agente independiente), adoptados
igual:**

- `AppointmentTriggerRunner` usa el contact de la cita para elegir teléfono,
  conversación y variables de la notificación saliente — separar "identidad del
  paciente" de "destinatario de la notificación" es una decisión de diseño
  propia, no se puede inferir solo de `last_used_at`.
- `is_primary` respondía la pregunta equivocada: elige un contacto **por
  paciente**, no un paciente **por contacto** — una madre puede ser `is_primary`
  para tres hijos a la vez sin contradicción. "Usar el primario si nadie ha
  escrito" seguía siendo ambiguo tal como estaba escrito.
- La migración "pura, reversible borrando tablas" es falsa tal como estaba
  escrita: `Contact` dispara callbacks al crear/actualizar — crear un Contact
  esqueleto para un teléfono secundario no es una operación sin efectos.

Las secciones de abajo (Data Model, Flujo, Migración, Phasing) ya incorporan
todas estas correcciones — este plan es la v2, no un parche sobre la v1.

## Reuse Audit (lo que ya existe, verificado leyendo código)

| Pieza | Dónde | Qué hace hoy |
|---|---|---|
| Resolución de Contact por teléfono | `app/services/twilio/incoming_message_service.rb:120-128` | 1 teléfono → 1 Contact, siempre; no hay lookup por documento. |
| Datos de paciente sobre Contact | `app/models/contact.rb:7-29,60-79` | `document_type` (enum cc/ti/ce/rc/pa/pep/ppt — valores explícitos `pa: 3`, `rc: 4`, no inferir orden por posición), `identifier` (reutilizado como "cédula"), `secondary_phone_number` (sin validación), `payer_id` → `belongs_to :payer`. |
| Modalidad de pago | `app/models/calendario/payer.rb` | `enum :kind, {particular, eps, plan_complementario, prepagada, poliza}`, unique key `(account_id, name)` — un nombre + una modalidad por fila, sin EPS de afiliación separada. |
| Bot de bienvenida | `app/listeners/calendario/welcome_bot_listener.rb`, `app/services/calendario/welcome_bot_flow_runner.rb`, `app/services/calendario/welcome_bot_appointment_actions.rb` | Todo el flujo confía ciegamente en `conversation.contact`. Guards de producción ya existentes y probados: `historical_import` (evita reaccionar a mensajes importados — causó un incidente real de 674 mensajes), `skip_welcome_bot` permanente, `responding_to_agent?`, exclusión por tag (`match_type: tag`), `already_handled_today?`. `WelcomeBotFlowRunner` ya tiene `on_unmatched`/`stale_reply?`/reintentos. No existe ninguna pregunta tipo "¿la gestión es para X?" ni ningún campo de paciente en `BotSession`. |
| Dependencias de paciente NO cubiertas por "Contact == paciente" hoy | `app/models/calendario/contact_session_credit.rb` (créditos de control, `belongs_to :contact`), `app/models/calendario/waitlist_entry.rb` (lista de espera, `belongs_to :contact`), `Appointment#control_requires_prior_history`/`#available_credit` (consultan `contact.calendario_appointments`/`contact.calendario_session_credits`) | Hoy "¿ya tuvo consulta previa?" y "¿tiene cupos disponibles?" se resuelven por el NÚMERO que escribe, no por la persona real — es el punto exacto donde el caso de uso central de este plan (familia comparte número) se rompe si no se migra. |
| Notificaciones salientes de citas | `Calendario::AppointmentTriggerRunner` (confirmación/recordatorio) | Usa el contact de la cita para resolver teléfono, conversación y variables Liquid — "identidad del paciente" y "destinatario del mensaje" están hoy fusionados en un solo campo. |
| Wizard "Solicitar datos" (WhatsApp Flow) | `app/services/calendario/send_personal_info_flow_service.rb`, `app/services/calendario/personal_info_flow_submission_service.rb` | Botón manual en el panel de contacto (`ContactInfo.vue:155-168`), **no está conectado al bot** — `PersonalInfoFlowSubmissionService#perform` solo actualiza `Contact` y termina, no sabe nada de `BotSession`. Pide `telefono_secundario` como uno de los campos — deja de tener sentido en el nuevo modelo. |
| UI de edición | `app/javascript/dashboard/routes/dashboard/conversation/contact/ContactForm.vue` | Formulario único y compartido (no es específico de `calendario/`) con `documentType`, `secondaryPhoneNumber`, `payerId` como campos planos de Contact — asume 1 Contact = 1 paciente. |
| "IPS" en el código hoy | `app/javascript/.../settings/ips/IpsPageRouteView.vue` | Es solo un agrupador de navegación en Ajustes. **No modela ninguna institución** — importante no confundirlo con el nuevo campo de EPS de afiliación de este plan. |
| Patrón `*_belongs_to_account` | `app/models/contact.rb:221-226` (`payer_belongs_to_account`), `app/models/calendario/appointment.rb:317-329`, `app/models/calendario/waitlist_entry.rb:57-69` | Convención ya establecida en todo el dominio: cada FK cruzada valida explícitamente que ambos lados pertenecen a la misma cuenta. La tabla puente nueva debe seguir el mismo patrón, no solo confiar en las FKs. |

### Hallazgo crítico: duplicados silenciosos ya existentes en producción

Si el número secundario de un paciente *ya* le ha escrito alguna vez a la bandeja
por su cuenta, Chatwoot ya le creó su propio `Contact` — sin relación con el
Contact del paciente original. Hoy no hay forma de saber cuántos casos así existen
sin auditar los datos reales (ver **Migración**, más abajo).

## Decisiones ya tomadas (en esta sesión, con el usuario)

**D1 — Modelo de datos: `Calendario::Patient` separado de `Contact`.**
Se evaluó mantener el paciente pegado a `Contact` (tabla puente entre dos
Contacts) contra separar por completo "quien escribe" de "a quién se gestiona".
Se eligió la separación completa: más alcance y más archivos tocados, pero el
dominio queda correcto a largo plazo — `Contact` vuelve a ser solo la identidad
de WhatsApp que escribe, y `Calendario::Patient` es la entidad real del paciente.

**D2 — EPS de afiliación y modalidad de la cita son dos campos independientes,
EN TABLAS DISTINTAS (corregido en la revisión externa).** `eps_affiliation_payer_id`
vive en `Patient` (la EPS a la que está afiliado, casi siempre presente, fija).
`payer_id` (modalidad de ESTA cita: particular/EPS directa/plan
complementario/póliza/Previsora) vive en **`Appointment`**, no en `Patient` —
un mismo paciente puede tener citas con modalidades distintas en momentos
distintos, y la v1 de este plan lo tenía mal ubicado.

**D3 — Migración de duplicados: auditoría primero, fusión manual después.** La
migración crea un `Patient` 1:1 por cada `Contact` existente sin adivinar
fusiones, y deja un reporte de candidatos a duplicado (mismo
`secondary_phone_number` que el `phone_number` de otro Contact, o mismo
nombre+documento) para revisión humana antes de fusionar.

**D4 — Autorización automática por coincidencia de documento, con registro
auditable (nueva, tras la revisión externa).** Si alguien escribe desde un
número nuevo y da el tipo+número de documento de un paciente existente, el
sistema lo autoriza de inmediato (sin cola de aprobación manual) pero la fila de
`calendario_contact_patient_authorizations` queda con `authorized_via` (`self` /
`document_match` / `manual`) y `authorized_at`, visible en el panel del paciente,
para que el personal pueda revisar y revocar si algo se ve raro. Se eligió sobre
exigir aprobación humana en cada caso nuevo porque la fricción de una cola de
verificación afectaría al 90%+ de casos legítimos (familia real) para mitigar un
riesgo que, para el tamaño de esta operación, es mejor detectar con
trazabilidad que bloquear por defecto.

## Data Model

```ruby
create_table :calendario_patients do |t|
  t.references :account, null: false
  t.string :name, null: false
  t.integer :document_type   # enum cc/ti/ce/rc/pa/pep/ppt -- MISMOS valores
                              # explicitos que Contact hoy (pa: 3, rc: 4, etc,
                              # copiar el enum literal, no reordenar)
  t.string :document_number  # antes Contact#identifier -- columna PROPIA, no
                              # reutiliza `identifier` (columna nativa de Chatwoot
                              # de uso genérico, no debe quedar pisada otra vez)
  t.references :eps_affiliation_payer, foreign_key: { to_table: :calendario_payers }
  t.date :date_of_birth
  t.string :address
  t.string :city
  t.timestamps
end
# indice unico (account_id, document_type, document_number) donde document_number
# no es null -- es la clave que usa el bot para buscar al paciente por documento.
# validacion: eps_affiliation_payer.account_id == account_id (patron
# *_belongs_to_account) Y eps_affiliation_payer.kind == 'eps'.
# NO tiene payer_id -- la modalidad de pago vive en Appointment (ver D2/abajo).

create_table :calendario_contact_patient_authorizations do |t|
  t.references :account, null: false
  t.references :contact, null: false   # quien escribe/gestiona (el numero)
  t.references :patient, null: false   # a quien puede gestionar
  t.boolean :is_primary, null: false, default: false
  t.string :authorized_via, null: false, default: 'self' # self|document_match|manual (D4)
  t.datetime :authorized_at, null: false
  t.datetime :last_used_at
  t.timestamps
end
# indice unico (contact_id, patient_id)
# indice unico parcial (patient_id) WHERE is_primary -- UN SOLO destinatario de
# notificacion por defecto por paciente (is_primary ya NO decide "quien es el
# paciente de esta sesion" -- ver correccion abajo, solo decide a que numero
# se le manda una notificacion si last_used_at nunca se ha llenado).
# validacion explicita *_belongs_to_account: contact.account_id == patient.account_id
#   == account_id de esta fila (patron ya usado en Contact/Appointment/WaitlistEntry,
#   no basta con las FKs).
# last_used_at se actualiza con with_lock (misma carrera que ya protege
# WelcomeBotAppointmentActions#perform_cancellation_step) -- solo decide el ORDEN
# de sugerencia en el bot, NUNCA el destinatario de una notificacion saliente
# (eso lo decide is_primary, explicito, ver Reuse Audit "Notificaciones salientes").

# calendario_appointments: agregar patient_id (FK nueva, nullable al inicio,
# on_delete: :restrict) Y payer_id (FK a calendario_payers, movida desde
# Patient/Contact -- la modalidad es un dato de LA CITA, no de la persona).
# contact_id y el payer_id viejo de Contact se mantienen como legado hasta la
# Fase 5 (ver Phasing).

# calendario_bot_sessions: agregar patient_id (FK nullable a calendario_patients)
# y resolution_phase (string: null|pending_confirmation|pending_document|
# pending_registration) -- el contrato real de "este es el paciente de la
# sesion" que la v1 de este plan nombraba sin definir.

# calendario_session_credits y calendario_waitlist_entries: agregar patient_id
# (FK nueva, mismo patron nullable-luego-backfill-luego-restrict que appointments),
# MISMA fase que Appointment -- no se puede dejar para despues sin romper el caso
# de uso central (ver Revision externa, hallazgo #1).
```

Relación:

```
Contact (quien escribe)  ──┐
                            ├──< calendario_contact_patient_authorizations >──┐
Contact (otro numero)    ──┘   (is_primary, last_used_at, authorized_via)    │
                                                                               ▼
                                                                   Calendario::Patient
                                                                   (document_type/number,
                                                                    eps_affiliation,
                                                                    dob, address, city)
                                                                               │
                                               ┌───────────────────────────────┼───────────────────┐
                                               ▼                               ▼                    ▼
                                    calendario_appointments        calendario_session_credits   calendario_waitlist_entries
                                    (patient_id, payer_id ←         (patient_id)                 (patient_id)
                                     modalidad de ESTA cita)
```

## Flujo (Bienvenida — resolución de paciente como pasos del motor existente, NO un motor nuevo)

**Corrección central tras la revisión externa:** la v1 de este plan insertaba un
paso "antes" de `WelcomeBotFlow`, como una etapa separada. Los dos revisores
independientes coincidieron en que eso reinventa reintentos, detección de
respuesta vieja, recordatorio/escalamiento y los guards de producción que
`Calendario::WelcomeBotListener`/`WelcomeBotFlowRunner` ya tienen. La v2 modela
la resolución de paciente como pasos **dentro** del mismo `BotSession`, con un
nuevo tipo de paso de acción (`resolve_patient`, simétrico a
`lookup_appointment`/`perform_cancellation` que ya existen en
`WelcomeBotAppointmentActions`).

```
Mensaje entrante
      │
      ▼
WelcomeBotListener: TODOS los guards actuales, SIN CAMBIO
(historical_import, skip_welcome_bot, responding_to_agent?,
 exclusion por tag, already_handled_today?)
      │
      ▼
¿BotSession activa? ──Sí──► advance! normal (sin cambios, incluye
      │                      stale_reply?/on_unmatched ya existentes)
      No
      ▼
match_for(inbox, texto, conversation) → flow
      │
      ▼
start!: si flow.requires_patient_resolution?, PREPEND los pasos
sintéticos de abajo antes de flow.steps (mismo BotSession, misma
maquinaria de reintentos/recordatorio/escalamiento)
      │
      ▼
¿Cuántas ContactPatientAuthorization tiene este Contact (quien escribe)?
      │
      ├─ 0 ──► Cliente nuevo de verdad. NO crear Patient todavía, NO
      │        preguntar nada de identidad todavía -- sale el bot
      │        EXACTAMENTE como hoy (triage normal sin cambios, incluida
      │        la aceptación de política de datos si ya existe ese paso).
      │        El Patient se materializa LAZY, recién en el formulario
      │        de datos de la Fase de Agendar cita (ver más abajo).
      │
      ├─ 1 ──► (requiere aceptación de política de datos primero, si no
      │        se ha aceptado todavía en esta conversación -- mismo gate
      │        que ya existe en el triage actual, confirmar al construir)
      │        step 'ask': "La diligencia que vas a realizar es en
      │        nombre de *Nombre*?" options:['Sí','No'],
      │        on_unmatched:'repeat' (ya existe)
      │        Sí → resolve_patient (paso de acción): patient_id=X con
      │             with_lock en el update de last_used_at, CONTINÚA
      │             directo al menú actual (Consultar cita/Agendar
      │             cita/Hablar con recepción), sin pedir nada más.
      │        No → "Ok, registro una nueva persona" → doc_type_step
      │
      ├─ 2 ──► igual, contra el de mayor last_used_at (o is_primary si
      │        ninguno tiene last_used_at). "No" → numbered list (2
      │        nombres + "Otro" = 3 botones, al límite exacto de Twilio)
      │
      └─ 3+ ─► salta directo a lista numerada de TODOS + "Otro" en texto
               libre (patrón IDIME: "Digita un número"), on_unmatched:
               'repeat' -- nunca handoff silencioso en este paso
      │
      ▼
doc_type_step: opciones = tipos de documento, EN LISTA (7 tipos > 3
botones de Twilio → SIEMPRE lista numerada, nunca botones aquí)
      │
      ▼
doc_number_step: "Digite su número de documento, sin puntos, comas,
guiones ni asteriscos, solo el número" -- texto libre, valida por
tipo, conserva ceros a la izquierda
      │
      ▼
resolve_patient_by_document (paso de acción, SOLO lookup -- la
creación real del Patient se defiere al formulario de datos de abajo,
no aquí; esto es la corrección clave tras releer el detalle exacto
que pidió el usuario: capturar documento es identificación liviana,
no todavía un alta completa):
      │
      ├─ Encontrado → find_or_create_by!(contact, patient) con rescate
      │   de ActiveRecord::RecordNotUnique (misma carrera que ya cubre
      │   el índice único parcial en otras tablas del dominio),
      │   authorized_via: 'document_match', authorized_at: now,
      │   last_used_at: now (D4: autoriza de inmediato, auditable).
      │   Ya tiene todos los datos -- CONTINÚA directo al menú actual,
      │   sin pedir el formulario de datos.
      │
      └─ No encontrado → NO crea Patient todavía. Guarda
         answers['_pending_document_type']/'_pending_document_number']
         como borrador, CONTINÚA igual al menú actual (Consultar
         cita/Agendar cita/Hablar con recepción) -- el alta real ocurre
         cuando de verdad agende (ver "Flujo de agendamiento" abajo),
         usando este documento ya capturado para no volver a pedirlo.
      │
      ▼
Menú actual (Consultar cita / Agendar cita / Hablar con recepción) --
sin cambios respecto a hoy. Ver "Flujo de agendamiento completo" más
abajo para lo que pasa al elegir "Agendar cita".
```

## Flujo de agendamiento completo (especialidad → modalidad → EPS/particular)

Agregado el 2026-11-30 a partir de una descripción paso a paso del usuario,
incluyendo el detalle exacto del cálculo de horarios. Esto es lo que pasa
dentro del menú (Consultar cita / Agendar cita / Hablar con recepción) al
elegir **Agendar cita** — continúa justo donde termina la sección anterior.

**Alcance MVP, explícito:** nos enfocamos primero en **Urología, consulta**.
Ginecología (y cualquier otra especialidad/tipo de cita) queda para después —
no se construye su rama todavía, solo se deja el punto de extensión (la
pregunta de especialidad ya lista la lista de servicios activos, agregar una
especialidad nueva es solo activarla, no tocar el flujo). El camino EPS se
automatiza solo hasta la captura de datos (sigue siendo el personal quien
agenda la cita con la EPS); el camino **particular se automatiza completo**,
de cotización a confirmación, sin intervención humana.

```
"Agendar cita" elegido
      │
      ▼
especialidad_step: "¿Qué especialidad?" lista de servicios activos
(MVP: solo Urología habilitada; Ginecología y otras quedan desactivadas
hasta que se decida construir esa rama)
      │
      ▼
modalidad_step: "¿Particular o EPS?"
      │
      ├─ EPS ──► "Para continuar con tu gestión necesitamos los
      │          siguientes datos para poder agendarte con tu EPS."
      │          Envía el formulario LARGO (WhatsApp Flow, el mismo
      │          solicitud_informacion_personal de hoy, adaptado: sin
      │          telefono_secundario, PRE-LLENA tipo/número de documento
      │          si ya se capturaron antes -- ver sección anterior, no
      │          se vuelve a pedir). Al enviarse: crea/completa el
      │          Patient (si no existía, authorized_via: 'self'), pero
      │          la CITA la sigue agendando el personal manualmente con
      │          los datos ya completos -- no se automatiza el agendamiento
      │          EPS en esta fase (hay reglas de autorización/convenio por
      │          EPS que hoy siguen siendo manuales, fuera de alcance aquí).
      │
      └─ Particular ──► sigue abajo (rama automática completa)
      │
      ▼
calculate_slots (paso de acción nuevo, Calendario::AvailableSlotFinder):
  - Para el profesional+servicio de Urología/consulta, busca desde AHORA
    hacia adelante la primera apertura libre >= duración del servicio
    (la duración ya es configurable por profesional/payer, ver feature
    existente de "duración variable" -- no un valor fijo de 20 min, ese
    número es solo el ejemplo que dio el usuario para ilustrar un hueco
    real entre dos citas ya agendadas, ej: una cita termina a las 11:00,
    la siguiente arranca a las 11:40 → hay un hueco de 11:00 a 11:40).
  - SIEMPRE dos opciones en DÍAS DISTINTOS, las más cercanas posibles. Si
    solo hay un día con cupo disponible, ofrece solo esa UNA opción (no
    inventa una segunda). Nunca dos horarios del mismo día.
      │
      ▼
Mensaje de cotización (plantilla NUEVA "particular_cotizacion", texto +
1 botón): "La consulta con el Dr. {{profesional}} vale ${{precio}}.
Estamos ubicados en {{direccion}}." Botón: "Agendar cita" (o "Agendar
cita más cercana")
      │
      ▼
Paciente toca el botón
      │
      ▼
Mensaje de opciones (plantilla NUEVA "particular_opciones_horario",
quick_reply, 3 botones EXACTO): "Opción 1: {{fecha_hora_1}} — {{direccion}}"
/ "Opción 2: {{fecha_hora_2}} — {{direccion}}" (solo si existe un segundo
día con cupo) / "Hablar con recepción"
      │
      ├─ "Hablar con recepción" ──► handoff normal, igual que el resto
      │                             del bot (nunca un callejón sin salida)
      │
      └─ Opción 1 o 2 elegida ──► answers['_chosen_slot'] = slot (NO se
         agenda todavía, se guarda nada más)
                  │
                  ▼
         ¿Ya hay _patient_id resuelto (de la sección anterior, encontrado
         por documento) o _pending_document_type/_number guardado?
                  │                                    │
                 Ya resuelto                      Solo hay borrador o nada
                  │                                    │
                  ▼                                    ▼
         salta directo a crear la cita          Envía formulario CORTO
         (ver abajo)                            (WhatsApp Flow NUEVO,
                                                 "solicitud_datos_particular":
                                                 nombre, documento -- PRE-
                                                 LLENADO si ya se capturó
                                                 antes --, lo mínimo para
                                                 el registro médico. SIN
                                                 pregunta de EPS/payer: la
                                                 modalidad particular ya
                                                 se eligió arriba)
                  │                                    │
                  │                                    ▼
                  │                           Al enviarse: resolve_or_
                  │                           create_patient (crea
                  │                           Patient si no existía,
                  │                           authorized_via: 'self')
                  │                                    │
                  └────────────────┬───────────────────┘
                                    ▼
                  AppointmentBookingService crea la cita en el
                  _chosen_slot EXACTO (nunca re-pregunta el horario,
                  nunca agenda antes de tener Patient resuelto -- esto
                  es justo lo que falló en el chat real citado en el
                  Addendum de abajo), payer_id = Particular,
                  status = confirmed
                                    │
                                    ▼
                  Confirmación automática (plantilla ya existente,
                  incluye precio/efectivo/qué traer -- sin cambios)
                                    │
                                    ▼
                  (ver Addendum más abajo: 20 min después, oferta de
                  pago anticipado -- sin cambios respecto a lo ya
                  diseñado ahí)
```

## Migración de datos existentes

Fase previa a cualquier cambio de comportamiento, en este orden:

1. **Auditoría (solo lectura, genera reporte):** por cuenta, listar Contacts
   donde `secondary_phone_number` coincide con el `phone_number` de otro
   Contact, y Contacts con nombre+documento muy similares. Entregar como CSV
   para revisión humana (D3) — nadie fusiona nada todavía.
2. **Backfill `Calendario::Patient` 1:1:** por cada Contact existente, crear un
   `Patient` copiando `document_type` (enum literal, no reordenado) /
   `identifier`→`document_number`/`custom_attributes['address']`/
   `additional_attributes['city']` — **ojo:** en el Flow actual, `city` guarda
   *ciudad de nacimiento*, no de residencia; no reinterpretar el dato al copiar.
   Sin enviar ningún mensaje, sin tocar conversaciones. Operaciones de creación
   de `Patient`/filas de autorización deben evitar disparar callbacks de
   `Contact` (no son operaciones "puras" automáticamente — verificar qué
   callbacks corren antes de asumir que no hacen nada).
3. **Autorización self:** por cada par Contact→Patient recién creado, una fila
   `calendario_contact_patient_authorizations` con `contact_id = patient's
   original contact`, `is_primary: true`, `authorized_via: 'self'`,
   `authorized_at: ahora`, `last_used_at: nil`.
4. **Teléfono secundario → autorización nueva:** si `secondary_phone_number`
   está presente y NO aparece en el reporte de duplicados (paso 1) como ya
   teniendo su propio Contact, crear un `Contact` esqueleto (sin mensajes, sin
   `ContactInbox` todavía) para ese número y autorizarlo contra el mismo
   `Patient`, `is_primary: false`, `authorized_via: 'manual'` (viene de un dato
   ya declarado por el paciente, no de un match automático).
5. **Fusión manual de los casos del reporte:** el usuario revisa el CSV del
   paso 1 y decide, caso por caso, fusionar (dos autorizaciones al mismo
   Patient) o dejarlos separados.
6. **Backfill de dependencias, en sub-fases verificables (no todas el mismo
   día — corrección tras la revisión externa, que marcó la Fase 2 original
   como "big bang disfrazado de strangler"):**
   - 6a. `appointments.patient_id` + `appointments.payer_id` (copiado del
     `payer_id` que tenía el Contact de esa cita en ese momento — es un
     snapshot, no una referencia viva).
   - 6b. `calendario_session_credits.patient_id`.
   - 6c. `calendario_waitlist_entries.patient_id`.
   - Cada sub-fase se verifica con un `COUNT` antes/después y queda con
     fallback a `contact_id` mientras `patient_id` sea null, antes de pasar a
     la siguiente.

Ningún paso de esta lista envía mensajes ni dispara triggers de notificación —
son operaciones de datos, verificables con un `COUNT` antes/después (con la
salvedad del paso 2 sobre callbacks de `Contact`, ya anotada).

## Open Decisions (pendientes, no bloquean el resto del plan)

1. ~~Nombre final de `eps_affiliation_payer_id`~~ — resuelto: no reabrir. El
   agente independiente lo marcó como bikeshedding de bajo valor; se procede
   con el nombre actual, reusando `Payer kind: eps`. Reabrir solo si aparece
   una necesidad real de campos adicionales (NIT, código del Ministerio) que
   `Payer` no tenga — no visto en el código ni pedido todavía.
2. **UI de edición.** `ContactForm.vue` es compartido por TODOS los canales de
   Chatwoot. Con un Contact pudiendo gestionar varios Patients, hace falta una
   vista nueva ("Pacientes gestionados por este contacto": lista + agregar/
   editar cada Patient) específica de Calendario, en vez de extender
   `ContactForm.vue`. Diseño de esa pantalla queda para la Fase 3, no bloquea
   esta arquitectura.
3. **Corrección de documento tras alta (no visto en v1).** Si personal corrige
   un `document_number` con un typo y el nuevo valor colisiona con otro
   `Patient` existente, no hay camino de fusión descrito más allá del batch de
   migración inicial (D3) — va a pasar en operación normal, se resuelve con el
   mismo flujo de fusión manual, documentado en la Fase 3/4.
4. **Catálogo de tipos de documento pendiente de confirmación final** — ya
   señalado como pendiente en el propio `contact.rb`; este plan no lo cambia,
   solo lo mueve de Contact a Patient con el mismo enum literal.

## Phasing (de menor a mayor riesgo — strangler real, sub-fases verificables una por una)

- **Fase 1 — aditiva, sin cambio de comportamiento:** migración (tablas nuevas +
  backfill de Patient/autorizaciones descrito arriba, pasos 1-5). `Contact`
  sigue teniendo sus columnas viejas intactas; nada lee `Patient` todavía.
  Reversible con solo borrar las tablas nuevas.
- **Fase 2 — backfill de dependencias, en sub-fases (6a→6b→6c), cada una
  verificada antes de la siguiente** (ver Migración, punto 6). Sigue sin cambiar
  comportamiento — solo rellena columnas nuevas con fallback a las viejas.
- **Fase 3 — cambiar lecturas del backend, modelo por modelo, no todas el mismo
  día:** `Calendario::Appointment` primero (incluyendo el chequeo de
  doble-reserva por `patient_id`, no solo `contact_id`), luego
  `AppointmentEventTrigger#applies_to?`/`AppointmentTriggerRunner` (separando
  explícitamente destinatario de notificación de identidad del paciente),
  luego `AppointmentBookingService`, `ContactSessionCredit`/`WaitlistEntry`,
  y por último `WelcomeBotAppointmentActions`. La UI Vue existente sigue sin
  tocarse en esta fase.
- **Fase 4 — UI nueva de pacientes:** pantalla "Pacientes gestionados por este
  contacto" en el panel de conversación (Open Decision #2), reemplaza los
  campos de paciente en `ContactForm.vue`.
- **Fase 5 — bot de resolución de paciente:** los pasos nuevos dentro del
  `BotSession`/`WelcomeBotFlowRunner` existente, descritos arriba. Requiere
  nueva plantilla de Twilio (quick_reply "¿la gestión es para X?") — mismo
  proceso de aprobación de Meta ya conocido, turnaround de horas a días. El
  gancho de reanudación del wizard de creación (ver Flujo, arriba) se construye
  en esta fase, no antes.
- **Fase 5b — flujo de agendamiento particular (Urología, consulta) +
  descuento por pago anticipado:** `Calendario::AvailableSlotFinder` (la pieza
  más grande, lógica nueva de verdad), las 5 plantillas de Twilio del Addendum,
  `Appointment.payment_confirmed_at`, el trigger de 20 min y
  `PaymentProofListener`. Depende de que la Fase 5 ya esté construida (usa el
  mismo `_patient_id`/documento ya capturado). El camino EPS solo automatiza
  la captura de datos en esta fase — el agendamiento con EPS lo sigue haciendo
  el personal a mano.
- **Fase 6 — limpieza:** eliminar `document_type`/`secondary_phone_number`/
  `identifier`-como-cédula/`payer_id` de `Contact`, y `contact_id` de
  `calendario_appointments`/`calendario_session_credits`/
  `calendario_waitlist_entries`, una vez verificado que nada los lee.

## Review Notes (auto-revisión antes de aprobar)

1. **Fusión nativa de Contacts en Chatwoot.** Chatwoot ya tiene una función core
   para fusionar dos Contacts duplicados, y hoy ese problema ya existe para
   `ContactSessionCredit`, `WaitlistEntry` y `Appointment.contact_id` —
   ninguno de los tres tiene protección documentada contra fusión nativa. El
   hook `after_merge` que se necesita debe cubrir los cuatro casos
   (autorizaciones + los tres modelos legado), no solo la tabla nueva. Se
   agrega como requisito de la Fase 2.
2. **Límite de botones de WhatsApp — afecta a documentos también.** Confirmado
   que no es solo la lista de pacientes: los 7 tipos de documento también
   superan el límite de 3 botones de Twilio, así que `doc_type_step` siempre
   usa lista numerada, no solo cuando hay 3+ pacientes.
3. **Integridad referencial.** `calendario_appointments.patient_id`,
   `.../session_credits.patient_id` y `.../waitlist_entries.patient_id` usan
   `on_delete: :restrict` (no `:cascade`) — borrar un `Patient` con historial
   debe fallar explícito, no arrastrar silenciosamente nada.
4. **Cobertura de specs a escribir en implementación** (no en este plan, solo
   señalado): migración de backfill (idempotencia), resolución del bot con
   0/1/2+ autorizaciones, carrera de `last_used_at` bajo `with_lock`, el gancho
   de reanudación del wizard de creación, y el guard de cuenta cruzada en la
   tabla de autorizaciones.

## Addendum: Flujo de agendamiento particular (cotización → horario → datos → pago anticipado)

Agregado el 2026-11-29 a partir de un chat real (`conversación #366`, citado por el
usuario) que muestra el flujo manual actual para un paciente particular — y el
bug exacto que motiva reordenar: la cita se creó para quien escribía antes de
confirmar que era "para mi señora madre", y nunca se corrigió. Esto confirma en
producción el problema central del plan (resolver identidad DESPUÉS de agendar
es tarde) y agrega un requisito nuevo: para particular, el orden correcto es
**cotizar → elegir horario → ahí sí pedir datos del paciente → agendar**, no al
revés (a diferencia del caso EPS/paciente ya conocido, donde el orden de la
sección "Flujo (Bienvenida)" de arriba sigue aplicando tal cual).

Esto es consistente con la materialización perezosa de `Patient` ya decidida en
ese flujo (sección Flujo arriba, caso "0 autorizaciones"): una consulta
particular que solo pregunta precio nunca dispara `doc_type_step` hasta que de
verdad hay una intención de agendar — lo nuevo aquí es DÓNDE se dispara ese paso
dentro del flujo particular: después de elegir horario, no antes.

### Qué ya existe vs. qué hay que construir (investigado leyendo código real)

| Pieza | Estado | Dónde |
|---|---|---|
| Calcular horarios libres (ej. "próximas 2 aperturas") | **No existe — construir desde cero.** Hoy todo lo relacionado a horario es validación booleana sobre un horario YA elegido a mano (`AppointmentAvailabilityChecker#within_availability?`, `AppointmentConflictFinder`, `OpenDayCoverage`), nunca un generador que itere y devuelva huecos libres. | `app/services/calendario/appointment_availability_checker.rb`, `app/services/calendario/appointment_conflict_finder.rb`, `app/services/calendario/open_day_coverage.rb`, `app/models/concerns/weekly_availability_window.rb` |
| Precio para modalidad particular | Ya existe, reusable tal cual | `Calendario::Service#price_for(payer)` |
| Mensaje con botones quick_reply de hasta 3 opciones | Ya existe el mecanismo (plantillas Twilio Content + `SendOnTwilioService#send_csat_template_message`), solo falta crear la plantilla nueva | `app/services/calendario/send_personal_info_flow_service.rb` (patrón a copiar), `Twilio::TemplateSyncService` |
| Texto del botón tocado | Llega en `Body` del mensaje entrante, mismo patrón que ya matchea el bot de bienvenida | `app/services/twilio/interactive_message_parser.rb` |
| Mensaje programado N minutos después de un cambio de estado | **Ya existe completo, cero código nuevo de scheduling** — `Calendario::AppointmentEventTrigger` (`on_status_change`, `delay_minutes`) + `AppointmentTriggerRunner` + `AppointmentTriggerFiring` (reserva única idempotente, revalida estado al correr) | `app/jobs/calendario/appointment_trigger_reminder_job.rb`, `app/services/calendario/appointment_trigger_runner.rb`, `app/models/calendario/appointment_trigger_firing.rb` |
| Recibir una foto de comprobante de pago | La infraestructura de adjuntos ya es genérica (cualquier imagen entrante se guarda como `Message` attachment) — **lo que no existe es clasificarla como "esto es un comprobante" y actuar** | `app/services/twilio/incoming_message_service.rb` (`attach_files`) |
| Campo de "cita pagada" | **No existe.** `Appointment` solo tiene `amount_to_collect` (override manual del monto a cobrar en el texto de confirmación), ningún `status`/columna de pago. `status` enum real: `pending/confirmed/attended/no_show/cancelled` | `app/models/calendario/appointment.rb:45` |
| Precio con descuento por pago anticipado | No existe ningún campo — hay que agregarlo | — |

### Flujo propuesto

**Ver la sección "Flujo de agendamiento completo (especialidad → modalidad →
EPS/particular)" más arriba — ahí está el diagrama completo y actualizado**
(cotización → botón → 2 opciones de horario en días distintos → formulario
corto → cita automática), incorporando el detalle exacto que dio el usuario
sobre el cálculo de huecos. Lo único que sigue viviendo aquí, sin cambio, es lo
que pasa DESPUÉS de confirmar la cita:

```
Appointment#status = confirmed (dispara la plantilla de confirmación ya
existente, sin cambios)
      │
      ▼
NUEVO Calendario::AppointmentEventTrigger (on_status_change, target_status:
confirmed, delay_minutes: 20, payer_kinds: ['particular'] -- campo que YA
existe y ya filtra por esto) → plantilla NUEVA "pago_anticipado_oferta" (texto,
sin botones): "Tenemos una oferta solo para ti: como ya confirmaste tu cita,
si transfieres ahora mismo a [cuenta Bancolombia], tu consulta pasa de
${{precio_normal}} a ${{precio_descuento}} (te ahorras ${{ahorro}}). No es
obligatorio -- puedes pagar en efectivo el día de tu cita igual. Este
descuento es válido por 30 minutos."
      │
      ▼
Paciente responde con foto (adjunto YA llega solo, es infraestructura
genérica) DENTRO de los 30 min de la oferta
      │
      ▼
NUEVO listener Calendario::PaymentProofListener (mismo patrón que
PersonalInfoFlowSubmissionService: se dispara en message_created si hay
adjunto de imagen Y existe una oferta de pago anticipado vigente sin
confirmar para la cita de esa conversación): marca
appointment.payment_confirmed_at = ahora, deja nota privada para que el
personal verifique el MONTO a mano (sin OCR, fuera de alcance), responde
confirmando recepción. El motivo de negocio (explícito del usuario): quien ya
pagó está más comprometido con la cita y es menos probable que cancele.
```

### Piezas nuevas a construir (resumen)

1. **`Calendario::AvailableSlotFinder`** (nuevo servicio) — dado
   profesional+servicio, combina `ProfessionalAvailability` (ventanas) menos
   citas existentes (conflicto) menos `BusinessHours`/festivos, devuelve las
   próximas N aperturas libres de la duración del servicio. **Es la pieza más
   grande de este addendum** — no hay nada reusable tal cual, es lógica nueva
   de verdad (iterar días, recortar huecos), a diferencia de todo lo demás en
   esta lista que reusa mecanismos ya construidos.
2. **Campo de descuento por pago anticipado** — nuevo, ej.
   `calendario_services.early_payment_price` (integer, nullable) o una fila
   específica en `ServicePrice`. Si no está configurado para ese servicio, el
   trigger de la oferta simplemente no aplica (`applies_to?` ya soporta
   filtrar por campos ausentes, mismo patrón que `payer_kinds` vacío = aplica
   a todos salvo que se exija presencia).
3. **`Appointment.payment_confirmed_at`** (datetime, nullable) — lo mínimo para
   "estado=pago" sin construir un módulo de pagos completo (sin verificación
   de monto automática, sin pasarela, sin reconciliación — fuera de alcance
   explícito, ver abajo).
4. **`Calendario::PaymentProofListener`** (nuevo) — clasifica un adjunto de
   imagen como comprobante solo si hay una oferta vigente sin confirmar.
5. **5 plantillas Twilio nuevas/adaptadas** (crear/editar en consola/API de
   Twilio Content, correr `Twilio::TemplateSyncService`, usar el `content_sid`
   resultante — ver también "Flujo de agendamiento completo" arriba):
   - `particular_cotizacion` (texto + 1 botón "Agendar cita").
   - `particular_opciones_horario` (quick_reply, hasta 3 botones: 1 o 2
     horarios + "Hablar con recepción").
   - `solicitud_datos_particular` (WhatsApp Flow NUEVO, corto: nombre +
     documento, pre-llenado si ya se capturó antes, SIN pregunta de EPS/payer
     — la modalidad particular ya se eligió en el paso anterior).
   - `solicitud_informacion_personal` adaptada (la que ya existe, para el
     camino EPS): quitar `telefono_secundario` (ya decidido en el plan
     principal) — el campo `payer_id` que ya pide se mapea ahora a
     `Appointment.payer_id` cuando aplique, no a `Patient` (consistente con D2).
   - `pago_anticipado_oferta` (texto simple, sin botones).

### NOT in scope (de este addendum)

- Verificación automática del monto del comprobante (OCR/lectura de imagen) —
  el personal lo revisa a mano antes de dar por buena la cita.
- Pasarela de pago o reconciliación contable — solo un flag visible
  (`payment_confirmed_at`), no un módulo de pagos.
- Generalizar el buscador de horarios a "varios profesionales/servicios a la
  vez" — el caso real citado es un profesional+servicio puntual; ampliarlo es
  una extensión futura, no bloquea esto.
- Automatizar la redacción de la cotización completa (precio+ubicación+médico)
  más allá de insertar los datos ya existentes vía Liquid — si falta algún dato
  de ubicación/profesional en el catálogo, se completa en Ajustes, no en este
  plan.

## NOT in scope (de este plan)

- Diseño de tabla/entidad de IPS (institución prestadora real, con sede/red) —
  se confirmó que el usuario se refería a EPS, no a IPS.
- Rediseño de `ContactForm.vue` en detalle (queda para la Fase 4, al momento de
  construir).
- Fusión automática de duplicados — decisión D3, siempre manual.
- Cola de aprobación manual para autorizaciones por documento — decisión D4,
  se eligió autorización automática con registro auditable en su lugar.

## GSTACK REVIEW REPORT

| Review | Trigger | Why | Runs | Status | Findings |
|---|---|---|---|---|---|
| Scope Challenge | usuario pidió `/gstack plan` sobre idea nueva | confirmar alcance antes de diseñar | 1 | PASSED | D1/D2/D3 resueltos con el usuario antes de escribir el modelo de datos |
| Reuse Audit | preferencia del usuario (Search Before Building) | evitar reinventar lo que ya existe en Chatwoot/Calendario | 1 | PASSED | `Calendario::Payer`, bot de bienvenida existente, wizard de WhatsApp Flow — todo reusado, nada reconstruido desde cero |
| Self-review (correctness/edge cases) | mandatorio del skill | detectar huecos antes de construir | 1 | PASSED_WITH_FINDINGS | 4 hallazgos en "Review Notes" v1, superados por la revisión externa |
| Outside Review | usuario pidió explícitamente "codex... lo revisen" | segunda opinión independiente, otro modelo | 1 | COMPLETED | Codex (`gpt-6-astra`, consult, effort medium): 6 P0 en modelo de datos, 3 P0 en flujo de bot. Propuso rediseño del flujo y recorte de alcance. Session guardada en `.context/codex-session-id`. |
| Independent Review | usuario pidió explícitamente "otro agente independiente" | segunda opinión sin ver el output de Codex, para comparar convergencia real | 1 | COMPLETED | Agente general-purpose, sin contexto de Codex: 3 P0 propios (créditos/waitlist no migrados, falta patrón `*_belongs_to_account`, doble-reserva por contact no patient) + convergencia independiente en payer/BotSession/motor-paralelo con Codex. |
| Flujo de agendamiento | usuario detalló paso a paso el flujo particular/EPS real con ejemplo de chat | capturar la secuencia exacta de negocio antes de construir | 1 | INCORPORADO | especialidad → modalidad → cálculo de horarios (2 días distintos) → cotización+botón → opciones → formulario corto → cita automática + descuento a 20 min, alcance MVP acotado a Urología/consulta |
| VERDICT | — | — | — | **DRAFT v3 — correcciones de ambas revisiones externas + flujo de agendamiento detallado, lista para construir por fases** | Fase 1 (migración aditiva) puede empezar sin más decisiones; Fases 4-5b requieren diseño de UI/plantillas Twilio antes de construir |

**OUTSIDE COVERAGE:** Codex consult completado (provider: OpenAI, modelo
`gpt-6-astra`), sandbox read-only, 278k tokens. Sin fallos ni timeouts.

**CROSS-MODEL:** Codex y el agente independiente (ambos leyendo el mismo código,
sin verse entre sí) convergieron de forma independiente en: inventario de
dependencias incompleto (créditos/waitlist), ubicación incorrecta de `payer_id`,
falta de estado de resolución en `BotSession`, y el riesgo de construir un motor
de bot paralelo en vez de reusar el existente. Esa convergencia cruzada es la
señal más fuerte de que esos 4 puntos eran reales, no ruido de un solo modelo.

**UNRESOLVED DECISIONS:**
- Diseño visual de "Pacientes gestionados por este contacto" (Fase 4) — no
  existe todavía, queda para esa fase.
- Especificación exacta de qué datos de la autorización quedan visibles en el
  panel del paciente para la auditoría de D4 (qué tanto detalle, a quién) — no
  bloquea Fase 1-3, se resuelve al diseñar la Fase 4.
- Confirmar si el paso de aceptación de política de datos ya existe hoy en el
  triage actual (los chats de ejemplo de EPS Sanitas/IDIME lo tienen) o hay que
  agregarlo — no bloquea el resto, se verifica al construir la Fase 5.
- Lista exacta de campos de `solicitud_datos_particular` (el formulario corto)
  más allá de nombre+documento — queda para cuando se diseñe esa plantilla en
  la Fase 5b, no bloquea la arquitectura.
- Datos reales de la cuenta Bancolombia / instrucciones de transferencia para
  la plantilla `pago_anticipado_oferta` — dato operativo del usuario, no de
  arquitectura, se completa al crear la plantilla en Twilio.
