# Runbook: roll out MFA to a user population without lockouts

The flow (`browser-step-up`) already supports OTP. Rolling out means **requiring** it for more
users in stages.

1. **Pilot (staff):** add the `staff` group to apps that use `admin-portal` (`minimum_acr = gold`).
   At their next login, users without OTP get the CONFIGURE_TOTP required action.
2. **Communicate** a week ahead: which authenticator apps work, screenshots, and the helpdesk contact.
3. **Customers in waves:** for each wave, set the `CONFIGURE_TOTP` required action on a batch of
   users with the Admin API (for example 5,000 per day), not all at once, so helpdesk load stays manageable.
   ```bash
   # per user: PUT /admin/realms/rac/users/{id}  {"requiredActions":["CONFIGURE_TOTP"]}
   ```
   For new users only: set `default_action = true` for CONFIGURE_TOTP in `modules/realm`.
4. **Watch per day:** `UPDATE_TOTP` events (enrolments), `LOGIN_ERROR` on the OTP step, and helpdesk
   ticket volume. **Pause the waves** if tickets spike.
5. **Finish:** once enrolment is around 99%, make apps request `gold` for sensitive actions, or set
   `minimum_acr` on the client.

## Lost phone / reset OTP (helpdesk)
1. Verify identity through the agreed out-of-band process. OTP reset is a social-engineering target.
2. Admin console → Users → user → Credentials → delete the OTP credential.
3. The user re-enrols at next login. The admin event records who removed it.
