/* global axios */
import ApiClient from './ApiClient';

// Recurso singular (un solo registro por cuenta) -- update pega directo a
// this.url, sin id, a diferencia del update(id, data) generico de ApiClient.
class CalendarioWaitlistConfirmationSettingAPI extends ApiClient {
  constructor() {
    super('calendario/waitlist_confirmation_setting', { accountScoped: true });
  }

  update(data) {
    return axios.patch(this.url, data);
  }
}

export default new CalendarioWaitlistConfirmationSettingAPI();
