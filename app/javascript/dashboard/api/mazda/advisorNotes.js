/* global axios */
import ApiClient from '../ApiClient';

class MazdaAdvisorNotesAPI extends ApiClient {
  constructor() {
    super('mazda/advisor_notes', { accountScoped: true });
  }

  // El snapshot NO viaja desde aquí: el servidor lo recalcula con estos
  // filtros y lo congela (ver AdvisorNotesController#note_attributes).
  create(payload) {
    return axios.post(this.url, payload);
  }

  review(id, outcome) {
    return axios.patch(`${this.url}/${id}/review`, { outcome });
  }

  listForAdvisor(advisor) {
    return axios.get(this.url, { params: { advisor } });
  }
}

export default new MazdaAdvisorNotesAPI();
