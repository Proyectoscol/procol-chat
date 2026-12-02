/* global axios */
import ApiClient from '../ApiClient';

class MazdaDataQualityFlagsAPI extends ApiClient {
  constructor() {
    super('mazda/data_quality_flags', { accountScoped: true });
  }

  get(status) {
    return axios.get(this.url, { params: { status } });
  }

  update(id, data) {
    return axios.patch(`${this.url}/${id}`, data);
  }
}

export default new MazdaDataQualityFlagsAPI();
