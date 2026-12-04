/* global axios */
import ApiClient from '../ApiClient';

class MazdaReportsAPI extends ApiClient {
  constructor() {
    super('mazda/report', { accountScoped: true });
  }

  show(params) {
    return axios.get(this.url, { params });
  }

  // `scope` debe coincidir con el que generó el número en el que se hizo
  // clic (all/won/delivered) — si no, el detalle no corresponde a la
  // tarjeta porque cada scope filtra el rango de fechas por una columna
  // distinta (order_date/closing_date/delivery_date).
  drilldown({ source, dimensions, filters, scope = 'all' }) {
    return axios.get(`${this.url}/drilldown`, {
      params: { ...filters, source, dimensions, scope },
    });
  }
}

export default new MazdaReportsAPI();
