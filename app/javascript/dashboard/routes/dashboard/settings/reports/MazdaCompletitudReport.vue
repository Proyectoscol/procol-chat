<script setup>
import { ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import ReportHeader from './components/ReportHeader.vue';
import ReportMetricCard from './components/ReportMetricCard.vue';
import Tabs from 'dashboard/components/ui/Tabs/Tabs.vue';
import TabsItem from 'dashboard/components/ui/Tabs/TabsItem.vue';
import MazdaFilterBar from './components/Mazda/MazdaFilterBar.vue';
import MazdaBreakdownTable from './components/Mazda/MazdaBreakdownTable.vue';
import MazdaAnomaliesTable from './components/Mazda/MazdaAnomaliesTable.vue';
import mazdaReportsAPI from 'dashboard/api/mazda/reports';
import mazdaImportBatchesAPI from 'dashboard/api/mazda/importBatches';
import mazdaDataQualityFlagsAPI from 'dashboard/api/mazda/dataQualityFlags';

const { t } = useI18n();

const activeTabIndex = ref(0);
const TABS = [
  t('MAZDA_REPORT.TABS.SUMMARY'),
  t('MAZDA_REPORT.TABS.ORDERS'),
  t('MAZDA_REPORT.TABS.ADVISORS'),
  t('MAZDA_REPORT.TABS.OPPORTUNITIES'),
];

const report = ref(null);
const isLoading = ref(false);
const uploading = ref('');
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

const onUpload = async ({ file, fileType }) => {
  uploading.value = fileType;
  try {
    await mazdaImportBatchesAPI.upload(file, fileType);
    useAlert(t('MAZDA_REPORT.UPLOAD.SUCCESS'));
    setTimeout(() => fetchReport(lastFilters.value), 4000);
  } catch (error) {
    useAlert(error?.response?.data?.error || t('MAZDA_REPORT.UPLOAD.ERROR'));
  } finally {
    uploading.value = '';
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
  value === null || value === undefined ? '—' : `${value}%`;
</script>

<template>
  <ReportHeader
    :header-title="t('MAZDA_REPORT.HEADER')"
    :header-description="t('MAZDA_REPORT.DESCRIPTION')"
  />

  <MazdaFilterBar
    :filter-options="report?.filter_options || {}"
    :uploading="uploading"
    @change="fetchReport"
    @upload="onUpload"
  />

  <Tabs :index="activeTabIndex" @change="activeTabIndex = $event">
    <TabsItem
      v-for="(tab, index) in TABS"
      :key="tab"
      :index="index"
      :name="tab"
      :show-badge="false"
    />
  </Tabs>

  <div v-if="report" class="mt-4 flex flex-col gap-4">
    <!-- RESUMEN -->
    <template v-if="activeTabIndex === 0">
      <div class="grid grid-cols-2 sm:grid-cols-4 gap-4">
        <ReportMetricCard
          :label="t('MAZDA_REPORT.SUMMARY.ORDERS')"
          :value="String(report.summary.orders_count)"
          :info-text="t('MAZDA_REPORT.SUMMARY.ORDERS_INFO')"
        />
        <ReportMetricCard
          :label="t('MAZDA_REPORT.SUMMARY.OPPORTUNITIES')"
          :value="String(report.summary.opportunities_count)"
          :info-text="t('MAZDA_REPORT.SUMMARY.OPPORTUNITIES_INFO')"
        />
        <ReportMetricCard
          :label="t('MAZDA_REPORT.SUMMARY.OPPORTUNITY_COMPLETENESS')"
          :value="fmtPct(report.summary.avg_opportunity_completeness)"
          :info-text="t('MAZDA_REPORT.SUMMARY.OPPORTUNITY_COMPLETENESS_INFO')"
        />
        <ReportMetricCard
          :label="t('MAZDA_REPORT.SUMMARY.ACCOUNT_COMPLETENESS')"
          :value="fmtPct(report.summary.avg_account_completeness)"
          :info-text="t('MAZDA_REPORT.SUMMARY.ACCOUNT_COMPLETENESS_INFO')"
        />
      </div>
      <MazdaAnomaliesTable
        :anomalies="report.anomalies"
        @review="onReviewAnomaly"
      />
      <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.SUMMARY.TOP_CITIES')"
          :key-label="t('MAZDA_REPORT.FILTERS.CITY')"
          :rows="report.orders_by_city"
          :limit="5"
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
        />
      </div>
    </template>

    <!-- PEDIDOS -->
    <template v-else-if="activeTabIndex === 1">
      <MazdaBreakdownTable
        :title="t('MAZDA_REPORT.ORDERS.BY_CITY')"
        :key-label="t('MAZDA_REPORT.FILTERS.CITY')"
        :rows="report.orders_by_city"
      />
      <MazdaBreakdownTable
        :title="t('MAZDA_REPORT.ORDERS.BY_VERSION')"
        :key-label="t('MAZDA_REPORT.FILTERS.PRODUCT')"
        :rows="
          report.orders_by_line_and_version.map(r => ({
            key: `${r.line} — ${r.product_name}`,
            count: r.count,
            pct: r.pct,
          }))
        "
      />
      <MazdaBreakdownTable
        :title="t('MAZDA_REPORT.ORDERS.BY_LINE')"
        :key-label="t('MAZDA_REPORT.FILTERS.LINE')"
        :rows="report.orders_by_line"
      />
      <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.ORDERS.BY_COLOR')"
          :key-label="t('MAZDA_REPORT.ORDERS.COLOR')"
          :rows="report.orders_by_color"
          :limit="10"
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
      />
      <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.ORDERS.COMMERCIAL_ACTIONS')"
          :key-label="t('MAZDA_REPORT.ORDERS.COMMERCIAL_ACTIONS')"
          :rows="report.orders_by_commercial_action"
        />
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.ORDERS.CAMPAIGN_ORIGIN')"
          :key-label="t('MAZDA_REPORT.ORDERS.CAMPAIGN_ORIGIN')"
          :rows="report.orders_by_campaign_origin"
        />
      </div>
      <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.ORDERS.SOAT')"
          :key-label="t('MAZDA_REPORT.ORDERS.SOAT')"
          :rows="report.orders_by_soat_insurer"
        />
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.ORDERS.POLICY')"
          :key-label="t('MAZDA_REPORT.ORDERS.POLICY')"
          :rows="report.orders_by_policy_insurer"
        />
      </div>
      <MazdaBreakdownTable
        :title="t('MAZDA_REPORT.ORDERS.DELIVERY_DURATION')"
        :key-label="t('MAZDA_REPORT.ORDERS.DELIVERY_DURATION')"
        :rows="report.orders_by_delivery_duration"
      />
    </template>

    <!-- ASESORES -->
    <template v-else-if="activeTabIndex === 2">
      <div
        class="bg-n-solid-1 border border-n-weak rounded-xl p-4 overflow-x-auto"
      >
        <h3 class="text-sm font-medium text-n-slate-12 mb-3">
          {{ t('MAZDA_REPORT.ADVISORS.RANKING') }}
        </h3>
        <table class="w-full text-sm">
          <thead>
            <tr class="text-left text-xs uppercase text-n-slate-10">
              <th class="py-1">{{ t('MAZDA_REPORT.FILTERS.ADVISOR') }}</th>
              <th class="py-1">{{ t('MAZDA_REPORT.FILTERS.CITY') }}</th>
              <th class="py-1 text-right">
                {{ t('MAZDA_REPORT.ADVISORS.ORDERS_COUNT') }}
              </th>
              <th class="py-1 text-right">
                {{ t('MAZDA_REPORT.PERCENT_SIGN') }}
              </th>
              <th class="py-1">{{ t('MAZDA_REPORT.ADVISORS.TOP_VERSION') }}</th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="row in report.advisor_ranking"
              :key="row.advisor"
              class="border-t border-n-weak"
            >
              <td class="py-1.5 text-n-slate-12">{{ row.advisor }}</td>
              <td class="py-1.5 text-n-slate-11">{{ row.city }}</td>
              <td class="py-1.5 text-right tabular-nums">
                {{ row.orders_count }}
              </td>
              <td class="py-1.5 text-right tabular-nums">
                {{ `${row.pct}%` }}
              </td>
              <td class="py-1.5 text-n-slate-11">
                {{ `${row.top_line} — ${row.top_product_name}` }}
              </td>
            </tr>
          </tbody>
        </table>
      </div>
      <div
        class="bg-n-solid-1 border border-n-weak rounded-xl p-4 overflow-x-auto"
      >
        <h3 class="text-sm font-medium text-n-slate-12 mb-3">
          {{ t('MAZDA_REPORT.ADVISORS.FUNNEL') }}
        </h3>
        <table class="w-full text-sm">
          <thead>
            <tr class="text-left text-xs uppercase text-n-slate-10">
              <th class="py-1">{{ t('MAZDA_REPORT.FILTERS.ADVISOR') }}</th>
              <th class="py-1 text-right">
                {{ t('MAZDA_REPORT.ADVISORS.OPPORTUNITIES_COUNT') }}
              </th>
              <th class="py-1 text-right">
                {{ t('MAZDA_REPORT.ADVISORS.CLOSING_RATE') }}
              </th>
              <th class="py-1 text-right">
                {{ t('MAZDA_REPORT.ADVISORS.AVG_COMPLETENESS') }}
              </th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="row in report.advisor_funnel"
              :key="row.advisor"
              class="border-t border-n-weak"
            >
              <td class="py-1.5 text-n-slate-12">{{ row.advisor }}</td>
              <td class="py-1.5 text-right tabular-nums">
                {{ row.opportunities_count }}
              </td>
              <td class="py-1.5 text-right tabular-nums">
                {{ `${row.closing_rate_pct}%` }}
              </td>
              <td class="py-1.5 text-right tabular-nums">
                {{ `${row.avg_opportunity_completeness}%` }}
              </td>
            </tr>
          </tbody>
        </table>
      </div>
      <MazdaAnomaliesTable
        :anomalies="
          report.anomalies.filter(a => a.flag_type === 'ciudad_distinta')
        "
        @review="onReviewAnomaly"
      />
    </template>

    <!-- OPORTUNIDADES -->
    <template v-else-if="activeTabIndex === 3">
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
      />
      <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.OPPORTUNITIES.BY_STAGE')"
          :key-label="t('MAZDA_REPORT.FILTERS.STAGE')"
          :rows="report.opportunities_by_stage"
        />
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.OPPORTUNITIES.BY_TEMPERATURE')"
          :key-label="t('MAZDA_REPORT.FILTERS.TEMPERATURE')"
          :rows="report.opportunities_by_temperature"
        />
      </div>
      <div
        v-for="cross in [
          {
            title: t('MAZDA_REPORT.OPPORTUNITIES.STAGE_CROSS_TYPE'),
            data: report.stage_cross_opportunity_type,
          },
          {
            title: t('MAZDA_REPORT.OPPORTUNITIES.STAGE_CROSS_ORIGIN'),
            data: report.stage_cross_origin,
          },
        ]"
        :key="cross.title"
        class="bg-n-solid-1 border border-n-weak rounded-xl p-4 overflow-x-auto"
      >
        <h3 class="text-sm font-medium text-n-slate-12 mb-3">
          {{ cross.title }}
        </h3>
        <table class="w-full text-sm">
          <thead>
            <tr class="text-left text-xs uppercase text-n-slate-10">
              <th class="py-1">{{ t('MAZDA_REPORT.FILTERS.STAGE') }}</th>
              <th
                v-for="dimension in cross.data.dimensions"
                :key="dimension"
                class="py-1 text-right"
              >
                {{ dimension }}
              </th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="(stage, index) in cross.data.stages"
              :key="stage"
              class="border-t border-n-weak"
            >
              <td class="py-1.5 text-n-slate-12">{{ stage }}</td>
              <td
                v-for="(count, dIndex) in cross.data.matrix[index]"
                :key="dIndex"
                class="py-1.5 text-right tabular-nums"
              >
                {{ count }}
              </td>
            </tr>
          </tbody>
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
              class="border-t border-n-weak"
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
        </table>
      </div>
      <div class="grid grid-cols-1 sm:grid-cols-3 gap-4">
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.OPPORTUNITIES.VEHICLE_USE')"
          :key-label="t('MAZDA_REPORT.OPPORTUNITIES.VEHICLE_USE')"
          :rows="report.opportunities_by_vehicle_use"
        />
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.OPPORTUNITIES.WHO_USES')"
          :key-label="t('MAZDA_REPORT.OPPORTUNITIES.WHO_USES')"
          :rows="report.opportunities_by_who_uses_vehicle"
        />
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.OPPORTUNITIES.MARITAL_STATUS')"
          :key-label="t('MAZDA_REPORT.OPPORTUNITIES.MARITAL_STATUS')"
          :rows="report.opportunities_by_marital_status"
        />
      </div>
      <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.OPPORTUNITIES.OCCUPATION')"
          :key-label="t('MAZDA_REPORT.OPPORTUNITIES.OCCUPATION')"
          :rows="report.opportunities_by_occupation"
          :limit="10"
        />
        <MazdaBreakdownTable
          :title="t('MAZDA_REPORT.OPPORTUNITIES.MONTHLY_INCOME')"
          :key-label="t('MAZDA_REPORT.OPPORTUNITIES.MONTHLY_INCOME')"
          :rows="report.opportunities_by_monthly_income"
        />
      </div>
      <MazdaBreakdownTable
        :title="t('MAZDA_REPORT.OPPORTUNITIES.QUOTING_OTHER_BRAND')"
        :key-label="t('MAZDA_REPORT.OPPORTUNITIES.QUOTING_OTHER_BRAND')"
        :rows="report.opportunities_by_quoting_other_brand"
      />
    </template>
  </div>
</template>
