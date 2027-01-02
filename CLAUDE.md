All code changes must be accompanied by specs.

All calls to any Controller or Service class must create a Log object for that class call.
All specs for a class must verify that a Log is created for that class call.
Unless the spec is specifically an integration spec, mock out calls to other classes to perform unit tests by default.
Integration specs should be grouped the same way as the class that is being called in the integration spec (e.g. `controllers/entities/create_entity_spec.rb` or `services/invoices/record_invoice_full_charge_service_spec.rb`).

All specs that validate that a Log is created should also validate that the correct number of Logs were created.
Specs for Logs should be in separate examples from examples that check business logic.
