// Estilo "cuadricula tipo Excel" compartido entre AppointmentRow y el
// encabezado de columnas de Agenda/Agendas -- pedido explicito del usuario:
// densidad alta, bordes rectos de 1px, filas bajas, tipografia clasica.
// Las mismas 12 columnas (hora, paciente, documento, telefono, servicio,
// entidad, valor a cobrar, chat, estado, reagendar, agendar-despues, borrar)
// se usan en los dos lugares, por eso la plantilla de grid vive en un solo
// sitio.
export const GRID_COLUMNS_CLASS =
  'grid-cols-[5.5rem_minmax(0,1.4fr)_5.5rem_5rem_minmax(0,1fr)_minmax(0,0.8fr)_5rem_1.25rem_7rem_1.5rem_1.5rem_1.5rem]';

// Tipografia clasica (Excel / sistemas administrativos de Windows) en vez
// de la fuente moderna del resto de la app -- arbitrary value de Tailwind,
// no una hoja de estilos nueva.
export const GRID_FONT_CLASS =
  "[font-family:Arial,Tahoma,'Segoe_UI',sans-serif]";

export const GRID_HEADER_ROW_CLASS =
  'grid items-center h-6 border-b border-n-slate-5 bg-n-slate-2 text-[11px] font-semibold text-n-slate-11 uppercase tracking-wide sticky top-0 z-10';

export const GRID_HEADER_CELL_CLASS =
  'flex items-center h-full px-1.5 border-r border-n-slate-5 truncate';
