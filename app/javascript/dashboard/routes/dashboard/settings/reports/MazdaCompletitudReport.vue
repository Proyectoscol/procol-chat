<script setup>
import { ref, computed, watch, nextTick, useTemplateRef } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import { useI18n } from 'vue-i18n';
import { useMapGetter } from 'dashboard/composables/store';
import { useAlert } from 'dashboard/composables';
import ReportHeader from './components/ReportHeader.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import MazdaFilterBar from './components/Mazda/MazdaFilterBar.vue';
import MazdaBreakdownTable from './components/Mazda/MazdaBreakdownTable.vue';
import MazdaAnomaliesTable from './components/Mazda/MazdaAnomaliesTable.vue';
import MazdaAdvisorComparisonTable from './components/Mazda/MazdaAdvisorComparisonTable.vue';
import MazdaAdvisorLineChart from './components/Mazda/MazdaAdvisorLineChart.vue';
import MazdaDonutChart from './components/Mazda/MazdaDonutChart.vue';
import MazdaOpportunitiesByMonthChart from './components/Mazda/MazdaOpportunitiesByMonthChart.vue';
import MazdaDrilldownModal from './components/Mazda/MazdaDrilldownModal.vue';
import MazdaDrilldownTable from './components/Mazda/MazdaDrilldownTable.vue';
import MazdaIndicatorCard from './components/Mazda/MazdaIndicatorCard.vue';
import MazdaAdvisorScoreboard from './components/Mazda/MazdaAdvisorScoreboard.vue';
import MazdaNoteDialog from './components/Mazda/MazdaNoteDialog.vue';
import MazdaNotesPanel from './components/Mazda/MazdaNotesPanel.vue';
import mazdaAdvisorNotesAPI from 'dashboard/api/mazda/advisorNotes';
import { useMazdaFocusedMode } from 'dashboard/composables/useMazdaFocusedMode';
import mazdaReportsAPI from 'dashboard/api/mazda/reports';
import { MAZDA_COMPLETITUD_TABS } from './mazdaCompletitudTabs';
import mazdaImportBatchesAPI from 'dashboard/api/mazda/importBatches';
import mazdaDataQualityFlagsAPI from 'dashboard/api/mazda/dataQualityFlags';

const { t } = useI18n();

// La sección visible la manda la ruta, no un estado local: cada una es un
// item del sidebar y un enlace compartible (ver mazdaCompletitudTabs.js).
const route = useRoute();
const router = useRouter();
const accountId = useMapGetter('getCurrentAccountId');
const activeTab = computed(
  () =>
    MAZDA_COMPLETITUD_TABS.find(tab => tab.routeName === route.name) ??
    MAZDA_COMPLETITUD_TABS[0]
);

const report = ref(null);
const isLoading = ref(false);
const uploading = ref(false);
const lastFilters = ref({});

const fetchReport = async filters => {
  lastFilters.value = filters;
  isLoading.value = true;
  try {
    const { data } = await mazdaReportsAPI.show(filters);
    report.value = data;
  } catch (error) {
    useAlert(t('MAZDA_REPORT.FETCH_ERROR'));
  } finally {
    isLoading.value = false;
  }
};

const sleep = ms =>
  new Promise(resolve => {
    setTimeout(resolve, ms);
  });

const FILE_TYPE_LABEL = {
  pedidos: t('MAZDA_REPORT.UPLOAD.ORDERS'),
  completitud: t('MAZDA_REPORT.UPLOAD.OPPORTUNITIES'),
};

const POLL_INTERVAL_MS = 2000;
const POLL_MAX_ATTEMPTS = 30;

// La carga corre en Sidekiq (puede tardar varios segundos); se consulta el
// batch hasta que quede "done"/"failed" en vez de adivinar con un timeout
// fijo, así el usuario sabe de verdad cuándo ya puede ver los datos.
const pollImportBatch = async batchId => {
  for (let attempt = 0; attempt < POLL_MAX_ATTEMPTS; attempt += 1) {
    // eslint-disable-next-line no-await-in-loop
    await sleep(POLL_INTERVAL_MS);
    // eslint-disable-next-line no-await-in-loop
    const { data: batch } = await mazdaImportBatchesAPI.show(batchId);
    if (batch.status === 'done') {
      const typeLabel = FILE_TYPE_LABEL[batch.file_type] || batch.file_type;
      useAlert(
        t('MAZDA_REPORT.UPLOAD.DONE', {
          type: typeLabel,
          inserted: batch.rows_inserted,
          updated: batch.rows_updated,
        })
      );
      fetchReport(lastFilters.value);
      return;
    }
    if (batch.status === 'failed') {
      useAlert(batch.error_detail || t('MAZDA_REPORT.UPLOAD.ERROR'));
      return;
    }
  }
  useAlert(t('MAZDA_REPORT.UPLOAD.TIMEOUT'));
};

const fileInput = useTemplateRef('fileInput');

const triggerUpload = () => {
  fileInput.value?.click();
};

const onFileSelected = async event => {
  const [file] = event.target.files;
  event.target.value = '';
  if (!file) return;

  uploading.value = true;
  try {
    const { data } = await mazdaImportBatchesAPI.upload(file);
    useAlert(t('MAZDA_REPORT.UPLOAD.SUCCESS'));
    await pollImportBatch(data.id);
  } catch (error) {
    useAlert(error?.response?.data?.error || t('MAZDA_REPORT.UPLOAD.ERROR'));
  } finally {
    uploading.value = false;
  }
};

const onReviewAnomaly = async flag => {
  // eslint-disable-next-line no-alert
  const note = window.prompt(t('MAZDA_REPORT.ANOMALIES.REVIEW_PROMPT'));
  if (note === null) return;
  await mazdaDataQualityFlagsAPI.update(flag.id, {
    status: 'reviewed',
    resolution_note: note,
  });
  fetchReport(lastFilters.value);
};

const fmtPct = value =>
  value === null || value === undefined ? 'N/A' : `${value}%`;

const liveRunAtLabel = computed(() => {
  if (!report.value?.live_run_at) return '';
  return new Intl.DateTimeFormat('es-CO', {
    dateStyle: 'long',
    timeStyle: 'short',
  }).format(new Date(report.value.live_run_at));
});

// El backend manda stage_breakdown con las etapas reales presentes en los
// datos filtrados (no una lista fija) para no asumir qué etapas existen.
const advisorFunnelStages = computed(() =>
  report.value?.advisor_funnel?.[0]
    ? Object.keys(report.value.advisor_funnel[0].stage_breakdown)
    : []
);

const sumBy = (rows, key) =>
  rows.reduce((sum, row) => sum + (Number(row[key]) || 0), 0);
// Promedio ponderado por oportunidades, no promedio simple de los promedios
// de cada asesor — si no, un asesor con 2 oportunidades pesaría igual que
// uno con 200.
const weightedAvg = (rows, valueKey, weightKey) => {
  const totalWeight = sumBy(rows, weightKey);
  if (!totalWeight) return null;
  const weightedSum = rows.reduce(
    (sum, row) =>
      sum + (Number(row[valueKey]) || 0) * (Number(row[weightKey]) || 0),
    0
  );
  return Math.round((weightedSum / totalWeight) * 10) / 10;
};

const advisorRankingTotal = computed(() =>
  sumBy(report.value?.advisor_ranking || [], 'orders_count')
);

const advisorFunnelTotals = computed(() => {
  const rows = report.value?.advisor_funnel || [];
  const opportunitiesCount = sumBy(rows, 'opportunities_count');
  const wonCount = sumBy(rows, 'won_count');
  return {
    opportunitiesCount,
    closingRatePct: opportunitiesCount
      ? Math.round((wonCount / opportunitiesCount) * 1000) / 10
      : 0,
    avgOpportunityCompleteness: weightedAvg(
      rows,
      'avg_opportunity_completeness',
      'opportunities_count'
    ),
    avgAccountCompleteness: weightedAvg(
      rows,
      'avg_account_completeness',
      'opportunities_count'
    ),
    stageTotals: advisorFunnelStages.value.map(stage =>
      rows.reduce((sum, row) => sum + (row.stage_breakdown[stage] || 0), 0)
    ),
  };
});

const closingRateByCityTotals = computed(() => {
  const rows = report.value?.closing_rate_by_city || [];
  const opportunitiesCount = sumBy(rows, 'opportunities_count');
  const wonCount = sumBy(rows, 'won_count');
  return {
    opportunitiesCount,
    closingRatePct: opportunitiesCount
      ? Math.round((wonCount / opportunitiesCount) * 1000) / 10
      : 0,
  };
});

// --- Dashboard gerencial: navegación por niveles y detalle en línea ---
const filterBar = useTemplateRef('filterBar');
const activeCardKey = ref(null);
const detailRows = ref([]);
const detailTotal = ref(null);
const detailTitle = ref('');
const detailLoading = ref(false);

// Asesores elegidos arriba en el comparador: la tabla de detalle de abajo
// se recorta a los mismos, en vez de listarlos todos por su cuenta.
const comparedAdvisorKeys = ref([]);

const comparedComparisonRows = computed(() => {
  const rows = report.value?.advisor_comparison || [];
  if (!comparedAdvisorKeys.value.length) return rows;
  return rows.filter(row =>
    comparedAdvisorKeys.value.includes(row.advisor_key)
  );
});

const cardTitle = card => t(`MAZDA_REPORT.CARDS.TITLES.${card.key}`);

const loadDetail = async ({ source, scope, title }) => {
  detailTitle.value = title;
  detailRows.value = [];
  detailLoading.value = true;
  try {
    const { data } = await mazdaReportsAPI.drilldown({
      source,
      filters: lastFilters.value,
      scope,
    });
    detailRows.value = data.rows;
    detailTotal.value = data.total;
  } catch (error) {
    useAlert(t('MAZDA_REPORT.DRILLDOWN.ERROR'));
  } finally {
    detailLoading.value = false;
  }
};

const onSelectCard = card => {
  if (!card.detail) return;
  activeCardKey.value = card.key;
  loadDetail({ ...card.detail, title: cardTitle(card) });
};

const onSelectAlert = card => {
  activeCardKey.value = card.key;
  loadDetail({
    ...card.alert.detail,
    title: `${cardTitle(card)} — ${t(`MAZDA_REPORT.CARDS.ALERTS.${card.alert.key}`, { count: card.alert.count })}`,
  });
};

const closeDetail = () => {
  activeCardKey.value = null;
  detailRows.value = [];
};

// Bajar un nivel: clic en una ciudad del desglose filtra por esa ciudad y
// el desglose pasa a mostrar sus asesores; clic en un asesor entra a él.
const onSelectBreakdown = ({ row }) => {
  const field =
    report.value?.breakdown_level === 'advisor' ? 'advisor' : 'city';
  const options = report.value?.filter_options?.[field] || [];
  const match =
    field === 'advisor'
      ? options.find(option => option.name === row.label)
      : options.find(option => option === row.label);
  if (!match) return;
  closeDetail();
  filterBar.value?.setField(field, [field === 'advisor' ? match.id : match]);
};

// Desde el comparador se entra al asesor: filtra por él y todo el informe
// (tarjetas incluidas) pasa a mostrar solo sus resultados.
// Lleva a Comparativa conservando los filtros actuales (viven en la barra,
// que no se desmonta al cambiar de sección), así el asesor en el que estabas
// llega preseleccionado y solo falta elegir con quién compararlo.
// La nota es SOBRE un asesor, así que el botón solo aparece cuando hay uno
// filtrado: sin eso no habría a quién asociarla.
const { overdueNotesCount } = useMazdaFocusedMode();
const followUpDialog = useTemplateRef('followUpDialog');
const notes = ref([]);
const followUpOf = ref(null);
const notesLoading = ref(false);

// Al cerrar una nota se abre el diálogo ya apuntando al mismo asesor y
// enlazado a la que se acaba de revisar, para que el historial quede como
// una cadena y no como notas sueltas.
const startFollowUp = note => {
  followUpOf.value = note;
  nextTick(() => followUpDialog.value?.open());
};

const fetchNotes = async () => {
  notesLoading.value = true;
  try {
    const { data } = await mazdaAdvisorNotesAPI.get();
    notes.value = data;
    const today = new Date().toISOString().slice(0, 10);
    overdueNotesCount.value = data.filter(
      note => note.status === 'pending' && note.review_on <= today
    ).length;
  } catch (error) {
    useAlert(t('MAZDA_REPORT.NOTES.LOAD_ERROR'));
  } finally {
    notesLoading.value = false;
  }
};

// Se recargan al entrar a la sección y tras crear una, no en cada petición
// del informe: son un histórico propio y no dependen del rango de arriba.
watch(
  () => activeTab.value.key,
  key => {
    if (key === 'notes') fetchNotes();
  },
  { immediate: true }
);

const noteDialog = useTemplateRef('noteDialog');

const notedAdvisorKey = computed(() => {
  const selected = lastFilters.value.advisor || [];
  return selected.length === 1 ? selected[0] : null;
});

const notedAdvisorName = computed(
  () =>
    (report.value?.filter_options?.advisor || []).find(
      option => option.id === notedAdvisorKey.value
    )?.name || ''
);

const goToComparison = () => {
  closeDetail();
  router.push({
    name: 'mazda_completitud_advisor_comparison',
    params: { accountId: accountId.value },
  });
};

const onSelectAdvisor = row => {
  closeDetail();
  filterBar.value?.setField('advisor', [row.advisor_key]);
};

// Subir: se limpia el filtro del nivel más profundo que esté puesto.
const onBreadcrumb = index => {
  closeDetail();
  const crumbs = report.value?.dashboard_breadcrumb || [];
  crumbs.slice(index + 1).forEach(crumb => {
    filterBar.value?.setField(crumb.level, []);
  });
};

const drilldownModal = useTemplateRef('drilldownModal');
const drilldownRows = ref([]);
const drilldownTotal = ref(null);
const drilldownTitle = ref('');
const drilldownLoading = ref(false);

const onDrilldown = async ({ source, dimensions, title, scope = 'all' }) => {
  drilldownTitle.value = title;
  drilldownRows.value = [];
  drilldownLoading.value = true;
  drilldownModal.value?.open();
  try {
    const { data } = await mazdaReportsAPI.drilldown({
      source,
      dimensions,
      filters: lastFilters.value,
      scope,
    });
    drilldownRows.value = data.rows;
    drilldownTotal.value = data.total;
  } catch (error) {
    useAlert(t('MAZDA_REPORT.DRILLDOWN.ERROR'));
  } finally {
    drilldownLoading.value = false;
  }
};
</script>

<template>
  <ReportHeader
    :header-title="t('MAZDA_REPORT.HEADER')"
    :header-description="t('MAZDA_REPORT.DESCRIPTION')"
  >
    <!-- Oculto a pedido del usuario (2026-12-04): Pedidos, Facturas y
    Completitud/Oportunidades ya entran por el scraper de escritorio
    (colautos-mazda-sync), que llama al MISMO endpoint import_batches que
    este botón — no se toca el backend, solo se oculta la carga manual.
    No borrar: puede querer reactivarla como respaldo. -->
    <Button
      v-show="false"
      ghost
      slate
      sm
      icon="i-lucide-upload"
      :label="t('MAZDA_REPORT.UPLOAD.LABEL')"
      :is-loading="uploading"
      @click="triggerUpload"
    />
    <input
      v-show="false"
      ref="fileInput"
      type="file"
      accept=".xlsx,.xls"
      class="hidden"
      @change="onFileSelected"
    />
  </ReportHeader>

  <div
    v-if="!['advisorComparison', 'notes'].includes(activeTab.key)"
    class="flex justify-end gap-2"
  >
    <Button
      v-if="notedAdvisorKey"
      ghost
      slate
      sm
      icon="i-lucide-sticky-note"
      :label="t('MAZDA_REPORT.NOTES.CREATE_CTA')"
      @click="noteDialog?.open()"
    />
    <Button
      ghost
      slate
      sm
      icon="i-lucide-scale"
      :label="t('MAZDA_REPORT.SCOREBOARD.COMPARE_CTA')"
      @click="goToComparison"
    />
  </div>

  <MazdaFilterBar
    v-show="activeTab.key !== 'notes'"
    ref="filterBar"
    :filter-options="report?.filter_options || {}"
    :locked-scope="report?.filter_scope || {}"
    :hide-date-range="activeTab.hideDateRange === true"
    @change="fetchReport"
  />

  <div v-if="report" class="mt-4 flex flex-col gap-4">
    <!-- RESUMEN -->
    <template v-if="activeTab.key === 'summary'">
      <nav
        v-if="report.dashboard_breadcrumb?.length"
        class="flex items-center gap-1 text-sm flex-wrap"
      >
        <template
          v-for="(crumb, index) in report.dashboard_breadcrumb"
          :key="crumb.level"
        >
          <span v-if="index" class="text-n-slate-9">/</span>
          <button
            type="button"
            class="rounded px-1 py-0.5"
            :class="
              index === report.dashboard_breadcrumb.length - 1
                ? 'text-n-slate-12 font-medium'
                : 'text-n-slate-11 hover:text-n-slate-12 hover:bg-n-alpha-2'
            "
            :disabled="index === report.dashboard_breadcrumb.length - 1"
            @click="onBreadcrumb(index)"
          >
            {{ crumb.label }}
          </button>
        </template>
      </nav>

      <div class="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-4 gap-4">
        <MazdaIndicatorCard
          v-for="card in report.dashboard_cards"
          :key="card.key"
          :card="card"
          :is-active="activeCardKey === card.key"
          @select="onSelectCard"
          @select-alert="onSelectAlert"
          @select-breakdown="onSelectBreakdown"
        />
      </div>

      <div
        v-if="activeCardKey"
        class="bg-n-solid-1 border border-n-weak rounded-xl p-4 flex flex-col gap-3"
      >
        <div class="flex items-center justify-between gap-3">
          <h3 class="text-sm font-medium text-n-slate-12">
            {{ detailTitle }}
          </h3>
          <Button
            ghost
            slate
            xs
            icon="i-lucide-x"
            :label="t('MAZDA_REPORT.CARDS.CLOSE_DETAIL')"
            @click="closeDetail"
          />
        </div>
        <MazdaDrilldownTable
          :title="detailTitle"
          :rows="detailRows"
          :is-loading="detailLoading"
          :total="detailTotal"
          max-height-class="max-h-[32rem]"
        />
      </div>
      <!-- Oculto a pedido del usuario — no borrar, puede querer mostrarlo luego -->
      <MazdaAnomaliesTable
        v-show="false"
        :anomalies="report.anomalies"
        @review="onReviewAnomaly"
      />
      <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.SUMMARY.TOP_CITIES')"
          :key-label="t('MAZDA_REPORT.FILTERS.CITY')"
          :rows="report.orders_by_city"
          :limit="5"
          source="orders"
          column="city"
          @drilldown="onDrilldown"
        />
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.SUMMARY.TOP_VERSIONS')"
          :key-label="t('MAZDA_REPORT.FILTERS.PRODUCT')"
          :rows="
            report.orders_by_line_and_version.map(r => ({
              key: r.product_name,
              count: r.count,
              pct: r.pct,
            }))
          "
          :limit="5"
          source="orders"
          column="product_name"
          @drilldown="onDrilldown"
        />
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.ORDERS.BY_LINE')"
          :key-label="t('MAZDA_REPORT.FILTERS.LINE')"
          :rows="report.orders_by_line"
          :limit="5"
          source="orders"
          column="line"
          @drilldown="onDrilldown"
        />
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.ORDERS.BY_COLOR')"
          :key-label="t('MAZDA_REPORT.ORDERS.COLOR')"
          :rows="report.orders_by_color"
          :limit="5"
          source="orders"
          column="color"
          @drilldown="onDrilldown"
        />
      </div>
    </template>

    <!-- PEDIDOS -->
    <template v-else-if="activeTab.key === 'orders'">
      <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
        <MazdaDonutChart
          :title="t('MAZDA_REPORT.ORDERS.INVOICED_BY_LINE')"
          :rows="report.invoiced_orders_by_line"
          source="invoices"
          column="line"
          @drilldown="onDrilldown"
        />
        <MazdaDonutChart
          :title="t('MAZDA_REPORT.ORDERS.DELIVERED_BY_LINE')"
          :rows="report.delivered_orders_by_line"
          source="orders"
          column="line"
          scope="delivered"
          @drilldown="onDrilldown"
        />
      </div>
      <MazdaAdvisorLineChart
        :data="report.invoiced_advisor_line_breakdown"
        :title="t('MAZDA_REPORT.ORDERS.INVOICED_BY_ADVISOR')"
        :hint="t('MAZDA_REPORT.ADVISORS.LINE_CHART_HINT')"
        source="invoices"
        @drilldown="onDrilldown"
      />
      <MazdaAdvisorLineChart
        :data="report.delivered_advisor_line_breakdown"
        :title="t('MAZDA_REPORT.ORDERS.DELIVERED_BY_ADVISOR')"
        :hint="t('MAZDA_REPORT.ADVISORS.LINE_CHART_HINT')"
        scope="delivered"
        @drilldown="onDrilldown"
      />
      <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
        <div class="bg-n-solid-1 border border-n-weak rounded-xl p-4">
          <h3 class="text-sm font-medium text-n-slate-12 mb-3">
            {{ t('MAZDA_REPORT.ORDERS.OPPORTUNITIES_VS_ORDERS') }}
          </h3>
          <div class="flex gap-4">
            <div class="flex-1 bg-n-alpha-1 rounded-lg p-3">
              <div class="text-xl font-semibold text-n-slate-12">
                {{ report.summary.opportunities_count }}
              </div>
              <div class="text-xs text-n-slate-10">
                {{ t('MAZDA_REPORT.SUMMARY.OPPORTUNITIES') }}
              </div>
            </div>
            <div class="flex-1 bg-n-alpha-1 rounded-lg p-3">
              <div class="text-xl font-semibold text-n-slate-12">
                {{ report.summary.orders_count }}
              </div>
              <div class="text-xs text-n-slate-10">
                {{ t('MAZDA_REPORT.SUMMARY.ORDERS') }}
              </div>
            </div>
          </div>
        </div>
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.ORDERS.BY_STATUS')"
          :key-label="t('MAZDA_REPORT.ORDERS.STATUS')"
          :rows="report.orders_by_status"
          source="orders"
          column="status"
          @drilldown="onDrilldown"
        />
      </div>
      <MazdaBreakdownTable
        :title="t('MAZDA_REPORT.ORDERS.BY_CITY')"
        :key-label="t('MAZDA_REPORT.FILTERS.CITY')"
        :rows="report.orders_by_city"
        source="orders"
        column="city"
        @drilldown="onDrilldown"
      />
      <MazdaBreakdownTable
        :title="t('MAZDA_REPORT.ORDERS.BY_VERSION')"
        :key-label="t('MAZDA_REPORT.FILTERS.PRODUCT')"
        :rows="
          report.orders_by_line_and_version.map(r => ({
            key: r.product_name,
            count: r.count,
            pct: r.pct,
          }))
        "
        source="orders"
        column="product_name"
        @drilldown="onDrilldown"
      />
      <MazdaBreakdownTable
        :title="t('MAZDA_REPORT.ORDERS.BY_LINE')"
        :key-label="t('MAZDA_REPORT.FILTERS.LINE')"
        :rows="report.orders_by_line"
        source="orders"
        column="line"
        @drilldown="onDrilldown"
      />
      <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.ORDERS.BY_COLOR')"
          :key-label="t('MAZDA_REPORT.ORDERS.COLOR')"
          :rows="report.orders_by_color"
          :limit="10"
          source="orders"
          column="color"
          @drilldown="onDrilldown"
        />
        <div class="bg-n-solid-1 border border-n-weak rounded-xl p-4">
          <h3 class="text-sm font-medium text-n-slate-12 mb-3">
            {{ t('MAZDA_REPORT.ORDERS.CREDIT_TRADE_IN') }}
          </h3>
          <div class="flex gap-4">
            <div class="flex-1 bg-n-alpha-1 rounded-lg p-3">
              <div class="text-xl font-semibold text-n-slate-12">
                {{ `${report.credit_and_trade_in.credit_approved_pct}%` }}
              </div>
              <div class="text-xs text-n-slate-10">
                {{ t('MAZDA_REPORT.ORDERS.CREDIT_APPROVED') }}
              </div>
            </div>
            <div class="flex-1 bg-n-alpha-1 rounded-lg p-3">
              <div class="text-xl font-semibold text-n-slate-12">
                {{ `${report.credit_and_trade_in.trade_in_pct}%` }}
              </div>
              <div class="text-xs text-n-slate-10">
                {{ t('MAZDA_REPORT.ORDERS.TRADE_IN') }}
              </div>
            </div>
          </div>
        </div>
      </div>
      <MazdaBreakdownTable
        :title="t('MAZDA_REPORT.ORDERS.BY_BANK')"
        :key-label="t('MAZDA_REPORT.ORDERS.BANK')"
        :rows="report.orders_by_bank"
        source="orders"
        column="bank"
        @drilldown="onDrilldown"
      />
      <MazdaBreakdownTable
        :title="t('MAZDA_REPORT.ORDERS.CAMPAIGN_ORIGIN')"
        :key-label="t('MAZDA_REPORT.ORDERS.CAMPAIGN_ORIGIN')"
        :rows="report.orders_by_campaign_origin"
        source="orders"
        column="campaign_origin"
        @drilldown="onDrilldown"
      />
      <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.ORDERS.SOAT')"
          :key-label="t('MAZDA_REPORT.ORDERS.SOAT')"
          :rows="report.orders_by_soat_insurer"
          source="orders"
          column="soat_insurer"
          @drilldown="onDrilldown"
        />
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.ORDERS.POLICY')"
          :key-label="t('MAZDA_REPORT.ORDERS.POLICY')"
          :rows="report.orders_by_policy_insurer"
          source="orders"
          column="policy_insurer"
          @drilldown="onDrilldown"
        />
      </div>
      <MazdaBreakdownTable
        :title="t('MAZDA_REPORT.ORDERS.DELIVERY_DURATION')"
        :key-label="t('MAZDA_REPORT.ORDERS.DELIVERY_DURATION')"
        :rows="report.orders_by_delivery_duration"
        source="orders"
        column="delivery_duration"
        @drilldown="onDrilldown"
      />
    </template>

    <!-- ASESORES -->
    <template v-else-if="activeTab.key === 'advisors'">
      <MazdaAdvisorLineChart
        :data="report.advisor_line_breakdown"
        @drilldown="onDrilldown"
      />
      <div class="bg-n-solid-1 border border-n-weak rounded-xl p-4">
        <h3 class="text-sm font-medium text-n-slate-12 mb-3">
          {{ t('MAZDA_REPORT.ADVISORS.RANKING') }}
        </h3>
        <div class="max-h-[480px] overflow-auto">
          <table class="w-full text-sm">
            <thead class="sticky top-0 z-10 bg-n-solid-1">
              <tr class="text-left text-xs uppercase text-n-slate-10">
                <th class="py-1 px-2">
                  {{ t('MAZDA_REPORT.FILTERS.ADVISOR') }}
                </th>
                <th class="py-1 px-2">{{ t('MAZDA_REPORT.FILTERS.CITY') }}</th>
                <th class="py-1 px-2 text-right">
                  {{ t('MAZDA_REPORT.ADVISORS.ORDERS_COUNT') }}
                </th>
                <th class="py-1 px-2 text-right">
                  {{ t('MAZDA_REPORT.ADVISORS.ORDERS_SHARE') }}
                </th>
                <th class="py-1 px-2">
                  {{ t('MAZDA_REPORT.ADVISORS.TOP_VERSION') }}
                </th>
              </tr>
            </thead>
            <tbody>
              <tr
                v-for="row in report.advisor_ranking"
                :key="row.advisor_key"
                class="border-t border-n-weak cursor-pointer hover:bg-n-alpha-1"
                @click="
                  onDrilldown({
                    source: 'orders',
                    dimensions: { advisor_name_normalized: row.advisor_key },
                    title: `${t('MAZDA_REPORT.FILTERS.ADVISOR')} · ${row.advisor}`,
                  })
                "
              >
                <td class="py-1.5 px-2 text-n-slate-12">{{ row.advisor }}</td>
                <td class="py-1.5 px-2 text-n-slate-11">{{ row.city }}</td>
                <td class="py-1.5 px-2 text-right tabular-nums">
                  {{ row.orders_count }}
                </td>
                <td class="py-1.5 px-2 text-right tabular-nums">
                  {{ `${row.pct}%` }}
                </td>
                <td class="py-1.5 px-2 text-n-slate-11">
                  {{ row.top_product_name }}
                </td>
              </tr>
            </tbody>
            <tfoot>
              <tr class="border-t-2 border-n-weak font-medium">
                <td class="py-1.5 px-2 text-n-slate-12">
                  {{ t('MAZDA_REPORT.TOTAL') }}
                </td>
                <td class="py-1.5 px-2" />
                <td class="py-1.5 px-2 text-right tabular-nums">
                  {{ advisorRankingTotal }}
                </td>
                <td class="py-1.5 px-2 text-right tabular-nums">
                  {{ `100${t('MAZDA_REPORT.PERCENT_SIGN')}` }}
                </td>
                <td class="py-1.5 px-2" />
              </tr>
            </tfoot>
          </table>
        </div>
      </div>
      <div class="bg-n-solid-1 border border-n-weak rounded-xl p-4">
        <h3 class="text-sm font-medium text-n-slate-12 mb-3">
          {{ t('MAZDA_REPORT.ADVISORS.FUNNEL') }}
        </h3>
        <div class="max-h-[480px] overflow-auto">
          <table class="w-full text-sm">
            <thead class="sticky top-0 z-10 bg-n-solid-1">
              <tr class="text-left text-xs uppercase text-n-slate-10">
                <th class="py-1 px-2">
                  {{ t('MAZDA_REPORT.FILTERS.ADVISOR') }}
                </th>
                <th class="py-1 px-2">{{ t('MAZDA_REPORT.FILTERS.CITY') }}</th>
                <th class="py-1 px-2 text-right">
                  {{ t('MAZDA_REPORT.ADVISORS.OPPORTUNITIES_COUNT') }}
                </th>
                <th class="py-1 px-2 text-right">
                  {{ t('MAZDA_REPORT.ADVISORS.CLOSING_RATE') }}
                </th>
                <th class="py-1 px-2 text-right">
                  {{ t('MAZDA_REPORT.ADVISORS.AVG_COMPLETENESS') }}
                </th>
                <th class="py-1 px-2 text-right">
                  {{ t('MAZDA_REPORT.ADVISORS.AVG_ACCOUNT_COMPLETENESS') }}
                </th>
                <th
                  v-for="stage in advisorFunnelStages"
                  :key="stage"
                  class="py-1 px-2 text-right whitespace-nowrap"
                >
                  {{ stage }}
                </th>
              </tr>
            </thead>
            <tbody>
              <tr
                v-for="row in report.advisor_funnel"
                :key="row.advisor_key"
                class="border-t border-n-weak"
              >
                <td
                  class="py-1.5 px-2 text-n-slate-12 cursor-pointer hover:underline"
                  @click="
                    onDrilldown({
                      source: 'opportunities',
                      dimensions: { advisor_name_normalized: row.advisor_key },
                      title: `${t('MAZDA_REPORT.FILTERS.ADVISOR')} · ${row.advisor}`,
                    })
                  "
                >
                  {{ row.advisor }}
                </td>
                <td class="py-1.5 px-2 text-n-slate-11">{{ row.city }}</td>
                <td class="py-1.5 px-2 text-right tabular-nums">
                  {{ row.opportunities_count }}
                </td>
                <td class="py-1.5 px-2 text-right tabular-nums">
                  {{ `${row.closing_rate_pct}%` }}
                </td>
                <td class="py-1.5 px-2 text-right tabular-nums">
                  {{ `${row.avg_opportunity_completeness}%` }}
                </td>
                <td class="py-1.5 px-2 text-right tabular-nums">
                  {{ `${row.avg_account_completeness}%` }}
                </td>
                <td
                  v-for="stage in advisorFunnelStages"
                  :key="stage"
                  class="py-1.5 px-2 text-right tabular-nums"
                  :class="
                    row.stage_breakdown[stage] &&
                    'cursor-pointer hover:underline'
                  "
                  @click="
                    row.stage_breakdown[stage] &&
                      onDrilldown({
                        source: 'opportunities',
                        dimensions: {
                          advisor_name_normalized: row.advisor_key,
                          stage,
                        },
                        title: `${row.advisor} · ${stage}`,
                      })
                  "
                >
                  {{ row.stage_breakdown[stage] }}
                </td>
              </tr>
            </tbody>
            <tfoot>
              <tr class="border-t-2 border-n-weak font-medium">
                <td class="py-1.5 px-2 text-n-slate-12">
                  {{ t('MAZDA_REPORT.TOTAL') }}
                </td>
                <td class="py-1.5 px-2" />
                <td class="py-1.5 px-2 text-right tabular-nums">
                  {{ advisorFunnelTotals.opportunitiesCount }}
                </td>
                <td class="py-1.5 px-2 text-right tabular-nums">
                  {{ `${advisorFunnelTotals.closingRatePct}%` }}
                </td>
                <td class="py-1.5 px-2 text-right tabular-nums">
                  {{ fmtPct(advisorFunnelTotals.avgOpportunityCompleteness) }}
                </td>
                <td class="py-1.5 px-2 text-right tabular-nums">
                  {{ fmtPct(advisorFunnelTotals.avgAccountCompleteness) }}
                </td>
                <td
                  v-for="(stageTotal, index) in advisorFunnelTotals.stageTotals"
                  :key="advisorFunnelStages[index]"
                  class="py-1.5 px-2 text-right tabular-nums"
                >
                  {{ stageTotal }}
                </td>
              </tr>
            </tfoot>
          </table>
        </div>
      </div>
      <!-- Oculto a pedido del usuario — no borrar, puede querer mostrarlo luego -->
      <MazdaAnomaliesTable
        v-show="false"
        :anomalies="
          report.anomalies.filter(a => a.flag_type === 'ciudad_distinta')
        "
        @review="onReviewAnomaly"
      />
    </template>

    <!-- COMPARATIVA DE ASESORES -->
    <template v-else-if="activeTab.key === 'advisorComparison'">
      <MazdaAdvisorScoreboard
        :scoreboard="report.advisor_scoreboard"
        :preselected="lastFilters.advisor || []"
        @select-advisor="onSelectAdvisor"
        @update:selected="comparedAdvisorKeys = $event"
      />
      <MazdaAdvisorComparisonTable
        :rows="comparedComparisonRows"
        @drilldown="onDrilldown"
      />
    </template>

    <!-- OPORTUNIDADES -->
    <template v-else-if="activeTab.key === 'opportunities'">
      <MazdaOpportunitiesByMonthChart
        :data="report.opportunities_by_month_and_type"
      />
      <MazdaDonutChart
        :title="t('MAZDA_REPORT.OPPORTUNITIES.BY_LINE')"
        :rows="report.opportunities_by_line"
        source="opportunities"
        column="product_line"
        @drilldown="onDrilldown"
      />
      <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.OPPORTUNITIES.COMPLETENESS_BY_CITY')"
          :key-label="t('MAZDA_REPORT.FILTERS.CITY')"
          :rows="
            report.completeness_by_city.map(r => ({
              key: r.key,
              count: r.count,
              pct: r.avg_opportunity_completeness,
            }))
          "
          source="opportunities"
          column="city"
          average-pct
          @drilldown="onDrilldown"
        />
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.OPPORTUNITIES.COMPLETENESS_BY_TYPE')"
          :key-label="t('MAZDA_REPORT.FILTERS.OPPORTUNITY_TYPE')"
          :rows="
            report.completeness_by_opportunity_type.map(r => ({
              key: r.key,
              count: r.count,
              pct: r.avg_opportunity_completeness,
            }))
          "
          source="opportunities"
          column="opportunity_type"
          average-pct
          @drilldown="onDrilldown"
        />
      </div>
      <MazdaBreakdownTable
        :title="t('MAZDA_REPORT.OPPORTUNITIES.COMPLETENESS_BY_LINE')"
        :key-label="t('MAZDA_REPORT.FILTERS.LINE')"
        :rows="
          report.completeness_by_product_line.map(r => ({
            key: r.key,
            count: r.count,
            pct: r.avg_opportunity_completeness,
          }))
        "
        source="opportunities"
        column="product_line"
        average-pct
        @drilldown="onDrilldown"
      />
      <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.OPPORTUNITIES.BY_STAGE')"
          :key-label="t('MAZDA_REPORT.FILTERS.STAGE')"
          :rows="report.opportunities_by_stage"
          source="opportunities"
          column="stage"
          @drilldown="onDrilldown"
        />
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.OPPORTUNITIES.BY_TEMPERATURE')"
          :key-label="t('MAZDA_REPORT.FILTERS.TEMPERATURE')"
          :rows="report.opportunities_by_temperature"
          source="opportunities"
          column="temperature"
          @drilldown="onDrilldown"
        />
      </div>
      <div
        v-for="cross in [
          {
            title: t('MAZDA_REPORT.OPPORTUNITIES.STAGE_CROSS_TYPE'),
            data: report.stage_cross_opportunity_type,
            dimensionColumn: 'opportunity_type',
          },
          {
            title: t('MAZDA_REPORT.OPPORTUNITIES.STAGE_CROSS_ORIGIN'),
            data: report.stage_cross_origin,
            dimensionColumn: 'source',
          },
        ]"
        :key="cross.title"
        class="bg-n-solid-1 border border-n-weak rounded-xl p-4 overflow-x-auto"
      >
        <h3 class="text-sm font-medium text-n-slate-12 mb-3">
          {{ cross.title }}
        </h3>
        <table class="text-sm border-separate border-spacing-0">
          <thead>
            <tr class="text-left text-xs uppercase text-n-slate-10">
              <th class="py-1 px-2 whitespace-nowrap">
                {{ t('MAZDA_REPORT.FILTERS.STAGE') }}
              </th>
              <th
                v-for="dimension in cross.data.dimensions"
                :key="dimension"
                class="py-1 px-2 text-right whitespace-nowrap"
              >
                {{ dimension }}
              </th>
              <th
                class="py-1 px-2 text-right whitespace-nowrap sticky right-0 bg-n-solid-1 shadow-[-4px_0_4px_-4px_rgba(0,0,0,0.15)]"
              >
                {{ t('MAZDA_REPORT.TOTAL') }}
              </th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="(stage, index) in cross.data.stages"
              :key="stage"
              class="border-t border-n-weak"
            >
              <td class="py-1.5 px-2 text-n-slate-12 whitespace-nowrap">
                {{ stage }}
              </td>
              <td
                v-for="(count, dIndex) in cross.data.matrix[index]"
                :key="dIndex"
                class="py-1.5 px-2 text-right tabular-nums whitespace-nowrap"
                :class="count && 'cursor-pointer hover:underline'"
                @click="
                  count &&
                    onDrilldown({
                      source: 'opportunities',
                      dimensions: {
                        stage,
                        [cross.dimensionColumn]: cross.data.dimensions[dIndex],
                      },
                      title: `${stage} · ${cross.data.dimensions[dIndex]}`,
                    })
                "
              >
                {{ count }}
              </td>
              <td
                class="py-1.5 px-2 text-right tabular-nums font-medium whitespace-nowrap sticky right-0 bg-n-solid-1 shadow-[-4px_0_4px_-4px_rgba(0,0,0,0.15)]"
              >
                {{ cross.data.matrix[index].reduce((a, b) => a + b, 0) }}
              </td>
            </tr>
          </tbody>
          <tfoot>
            <tr class="border-t-2 border-n-weak font-medium">
              <td class="py-1.5 px-2 text-n-slate-12 whitespace-nowrap">
                {{ t('MAZDA_REPORT.TOTAL') }}
              </td>
              <td
                v-for="(dimension, dIndex) in cross.data.dimensions"
                :key="dimension"
                class="py-1.5 px-2 text-right tabular-nums whitespace-nowrap"
              >
                {{
                  cross.data.matrix.reduce((sum, row) => sum + row[dIndex], 0)
                }}
              </td>
              <td
                class="py-1.5 px-2 text-right tabular-nums whitespace-nowrap sticky right-0 bg-n-solid-1 shadow-[-4px_0_4px_-4px_rgba(0,0,0,0.15)]"
              >
                {{
                  cross.data.matrix.reduce(
                    (sum, row) => sum + row.reduce((a, b) => a + b, 0),
                    0
                  )
                }}
              </td>
            </tr>
          </tfoot>
        </table>
      </div>
      <div
        class="bg-n-solid-1 border border-n-weak rounded-xl p-4 overflow-x-auto"
      >
        <h3 class="text-sm font-medium text-n-slate-12 mb-3">
          {{ t('MAZDA_REPORT.OPPORTUNITIES.CLOSING_RATE_BY_CITY') }}
        </h3>
        <table class="w-full text-sm">
          <thead>
            <tr class="text-left text-xs uppercase text-n-slate-10">
              <th class="py-1">{{ t('MAZDA_REPORT.FILTERS.CITY') }}</th>
              <th class="py-1 text-right">
                {{ t('MAZDA_REPORT.ADVISORS.OPPORTUNITIES_COUNT') }}
              </th>
              <th class="py-1 text-right">
                {{ t('MAZDA_REPORT.ADVISORS.CLOSING_RATE') }}
              </th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="row in report.closing_rate_by_city"
              :key="row.city"
              class="border-t border-n-weak cursor-pointer hover:bg-n-alpha-1"
              @click="
                onDrilldown({
                  source: 'opportunities',
                  dimensions: { city: row.city },
                  title: `${t('MAZDA_REPORT.FILTERS.CITY')} · ${row.city}`,
                })
              "
            >
              <td class="py-1.5 text-n-slate-12">{{ row.city }}</td>
              <td class="py-1.5 text-right tabular-nums">
                {{ row.opportunities_count }}
              </td>
              <td class="py-1.5 text-right tabular-nums">
                {{ `${row.closing_rate_pct}%` }}
              </td>
            </tr>
          </tbody>
          <tfoot>
            <tr class="border-t-2 border-n-weak font-medium">
              <td class="py-1.5 text-n-slate-12">
                {{ t('MAZDA_REPORT.TOTAL') }}
              </td>
              <td class="py-1.5 text-right tabular-nums">
                {{ closingRateByCityTotals.opportunitiesCount }}
              </td>
              <td class="py-1.5 text-right tabular-nums">
                {{ `${closingRateByCityTotals.closingRatePct}%` }}
              </td>
            </tr>
          </tfoot>
        </table>
      </div>
      <div class="grid grid-cols-1 sm:grid-cols-3 gap-4">
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.OPPORTUNITIES.VEHICLE_USE')"
          :key-label="t('MAZDA_REPORT.OPPORTUNITIES.VEHICLE_USE')"
          :rows="report.opportunities_by_vehicle_use"
          source="opportunities"
          column="vehicle_use"
          @drilldown="onDrilldown"
        />
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.OPPORTUNITIES.WHO_USES')"
          :key-label="t('MAZDA_REPORT.OPPORTUNITIES.WHO_USES')"
          :rows="report.opportunities_by_who_uses_vehicle"
          source="opportunities"
          column="who_uses_vehicle"
          @drilldown="onDrilldown"
        />
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.OPPORTUNITIES.MARITAL_STATUS')"
          :key-label="t('MAZDA_REPORT.OPPORTUNITIES.MARITAL_STATUS')"
          :rows="report.opportunities_by_marital_status"
          source="opportunities"
          column="marital_status"
          @drilldown="onDrilldown"
        />
      </div>
      <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.OPPORTUNITIES.OCCUPATION')"
          :key-label="t('MAZDA_REPORT.OPPORTUNITIES.OCCUPATION')"
          :rows="report.opportunities_by_occupation"
          :limit="10"
          source="opportunities"
          column="occupation"
          @drilldown="onDrilldown"
        />
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.OPPORTUNITIES.MONTHLY_INCOME')"
          :key-label="t('MAZDA_REPORT.OPPORTUNITIES.MONTHLY_INCOME')"
          :rows="report.opportunities_by_monthly_income"
          source="opportunities"
          column="monthly_income_range"
          @drilldown="onDrilldown"
        />
      </div>
      <MazdaBreakdownTable
        :title="t('MAZDA_REPORT.OPPORTUNITIES.QUOTING_OTHER_BRAND')"
        :key-label="t('MAZDA_REPORT.OPPORTUNITIES.QUOTING_OTHER_BRAND')"
        :rows="report.opportunities_by_quoting_other_brand"
        source="opportunities"
        column="quoting_other_brand"
        @drilldown="onDrilldown"
      />
    </template>

    <!-- SALESFORCE EN VIVO -->
    <template v-else-if="activeTab.key === 'notes'">
      <MazdaNotesPanel
        :notes="notes"
        :is-loading="notesLoading"
        @reviewed="fetchNotes"
        @chain="startFollowUp"
      />
    </template>

    <template v-else-if="activeTab.key === 'live'">
      <p class="text-sm text-n-slate-11">
        {{ t('MAZDA_REPORT.LIVE.DESCRIPTION', { date: liveRunAtLabel }) }}
      </p>
      <div class="bg-n-solid-1 border border-n-weak rounded-xl p-4">
        <h3 class="text-sm font-medium text-n-slate-12 mb-3">
          {{ t('MAZDA_REPORT.LIVE.MSI_NPS') }}
        </h3>
        <div class="max-h-[480px] overflow-auto">
          <table class="w-full text-sm">
            <thead class="sticky top-0 z-10 bg-n-solid-1">
              <tr class="text-left text-xs uppercase text-n-slate-10">
                <th class="py-1 px-2">
                  {{ t('MAZDA_REPORT.LIVE.SUCURSAL') }}
                </th>
                <th class="py-1 px-2">{{ t('MAZDA_REPORT.LIVE.ASESOR') }}</th>
                <th class="py-1 px-2 text-right">
                  {{ t('MAZDA_REPORT.LIVE.NPS') }}
                </th>
                <th class="py-1 px-2 text-right">
                  {{ t('MAZDA_REPORT.LIVE.MSI') }}
                </th>
              </tr>
            </thead>
            <tbody>
              <tr
                v-for="row in report.msi_nps_ranking"
                :key="`${row.sucursal}-${row.asesor}`"
                class="border-t border-n-weak"
              >
                <td class="py-1.5 px-2 text-n-slate-11">
                  {{ row.sucursal }}
                </td>
                <td class="py-1.5 px-2 text-n-slate-12">{{ row.asesor }}</td>
                <td class="py-1.5 px-2 text-right tabular-nums">
                  {{ row.nps }}
                </td>
                <td class="py-1.5 px-2 text-right tabular-nums">
                  {{ row.msi }}
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </div>
      <div class="bg-n-solid-1 border border-n-weak rounded-xl p-4">
        <h3 class="text-sm font-medium text-n-slate-12 mb-3">
          {{ t('MAZDA_REPORT.LIVE.BACKLOG') }}
        </h3>
        <table class="w-full text-sm">
          <thead>
            <tr class="text-left text-xs uppercase text-n-slate-10">
              <th class="py-1 px-2">{{ t('MAZDA_REPORT.LIVE.LINEA') }}</th>
              <th
                v-for="sucursal in report.backlog_matrix.sucursales"
                :key="sucursal"
                class="py-1 px-2 text-right"
              >
                {{ sucursal }}
              </th>
              <th class="py-1 px-2 text-right">
                {{ t('MAZDA_REPORT.TOTAL') }}
              </th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="row in report.backlog_matrix.rows"
              :key="row.linea"
              class="border-t border-n-weak"
            >
              <td class="py-1.5 px-2 text-n-slate-12">{{ row.linea }}</td>
              <td
                v-for="sucursal in report.backlog_matrix.sucursales"
                :key="sucursal"
                class="py-1.5 px-2 text-right tabular-nums"
              >
                {{ row.values[sucursal] }}
              </td>
              <td class="py-1.5 px-2 text-right tabular-nums font-medium">
                {{ row.total }}
              </td>
            </tr>
          </tbody>
        </table>
      </div>
      <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.LIVE.PEDIDOS_PENDIENTES')"
          :key-label="t('MAZDA_REPORT.LIVE.ASESOR')"
          :rows="report.pedidos_pendientes_ranking"
        />
      </div>
      <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.LIVE.ACUMULADO_OPORTUNIDADES')"
          key-label="Día"
          :rows="report.acumulado_oportunidades_3_meses"
        />
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.LIVE.ACUMULADO_FACTURACION')"
          key-label="Día"
          :rows="report.acumulado_facturacion_3_meses"
        />
      </div>
      <div class="bg-n-solid-1 border border-n-weak rounded-xl p-4">
        <h3 class="text-sm font-medium text-n-slate-12 mb-3">
          {{ t('MAZDA_REPORT.LIVE.EVOLUCION_ASESOR_MES') }}
        </h3>
        <div class="max-h-[480px] overflow-auto">
          <table class="w-full text-sm">
            <thead class="sticky top-0 z-10 bg-n-solid-1">
              <tr class="text-left text-xs uppercase text-n-slate-10">
                <th class="py-1 px-2">{{ t('MAZDA_REPORT.LIVE.ASESOR') }}</th>
                <th class="py-1 px-2">{{ t('MAZDA_REPORT.LIVE.MES') }}</th>
                <th class="py-1 px-2 text-right">
                  {{ t('MAZDA_REPORT.LIVE.LEADS') }}
                </th>
                <th class="py-1 px-2 text-right">
                  {{ t('MAZDA_REPORT.LIVE.LEADS_VENTA_EFECTIVA') }}
                </th>
                <th class="py-1 px-2 text-right">
                  {{ t('MAZDA_REPORT.LIVE.EFECTIVIDAD') }}
                </th>
                <th class="py-1 px-2 text-right">
                  {{ t('MAZDA_REPORT.LIVE.PCT_GANADOS') }}
                </th>
                <th class="py-1 px-2 text-right">
                  {{ t('MAZDA_REPORT.LIVE.PCT_PERDIDOS') }}
                </th>
                <th class="py-1 px-2 text-right">
                  {{ t('MAZDA_REPORT.LIVE.PCT_LLENADO') }}
                </th>
                <th class="py-1 px-2 text-right">
                  {{ t('MAZDA_REPORT.LIVE.TIEMPO_PRIMER_CONTACTO') }}
                </th>
              </tr>
            </thead>
            <tbody>
              <tr
                v-for="row in report.evolucion_asesor_mes"
                :key="`${row.asesor}-${row.mes}`"
                class="border-t border-n-weak"
              >
                <td class="py-1.5 px-2 text-n-slate-12">{{ row.asesor }}</td>
                <td class="py-1.5 px-2 text-n-slate-11">{{ row.mes }}</td>
                <td class="py-1.5 px-2 text-right tabular-nums">
                  {{ row.leads }}
                </td>
                <td class="py-1.5 px-2 text-right tabular-nums font-medium">
                  {{ row.leads_venta_efectiva }}
                </td>
                <td class="py-1.5 px-2 text-right tabular-nums">
                  {{ fmtPct(row.efectividad_pct) }}
                </td>
                <td class="py-1.5 px-2 text-right tabular-nums">
                  {{ fmtPct(row.pct_ganados) }}
                </td>
                <td class="py-1.5 px-2 text-right tabular-nums">
                  {{ fmtPct(row.pct_perdidos) }}
                </td>
                <td class="py-1.5 px-2 text-right tabular-nums">
                  {{ fmtPct(row.pct_llenado_modelo_leads) }}
                </td>
                <td class="py-1.5 px-2 text-right tabular-nums">
                  {{ row.tiempo_promedio_primer_contacto_min }}
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </div>
    </template>
  </div>

  <MazdaNoteDialog
    v-if="notedAdvisorKey"
    ref="noteDialog"
    :advisor-key="notedAdvisorKey"
    :advisor-name="notedAdvisorName"
    :filters="lastFilters"
    @created="fetchNotes"
  />

  <MazdaNoteDialog
    v-if="followUpOf"
    ref="followUpDialog"
    :advisor-key="followUpOf.advisor_name_normalized"
    :advisor-name="followUpOf.advisor_name"
    :filters="followUpOf.filters"
    :parent-note-id="followUpOf.id"
    @created="fetchNotes"
  />

  <MazdaDrilldownModal
    ref="drilldownModal"
    :title="drilldownTitle"
    :rows="drilldownRows"
    :is-loading="drilldownLoading"
    :total="drilldownTotal"
  />
</template>
