/* global axios */
import ApiClient from '../ApiClient';

class MazdaReportsAPI extends ApiClient {
  constructor() {
    super('mazda/report', { accountScoped: true });
  }

  show(params) {
    return axios.get(this.url, { params });
  }
}

export default new MazdaReportsAPI();
