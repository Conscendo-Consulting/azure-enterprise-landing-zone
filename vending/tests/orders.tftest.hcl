mock_provider "azurerm" {}
variables {
  tenant_id              = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
  bootstrap_subscription = "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"
}
run "no_order" {
  command = plan
  assert {
    condition     = length(azurerm_subscription.zone) == 0
    error_message = "Unexpected purchase."
  }
}
run "valid" {
  command = plan
  variables { order = { prefix = "care", environment = "dev", billing_scope = "/providers/Microsoft.Billing/billingAccounts/123456/billingProfiles/ABCD-EFGH-IJK/invoiceSections/MNOP-QRST-UVW", ticket = "CHG123456", confirmation = "create-five-care-dev" } }
  assert {
    condition     = length(azurerm_subscription.zone) == 5 && alltrue([for k in ["management", "identity", "connectivity", "claims", "intake"] : azurerm_subscription.zone[k].alias == "care-dev-${k}"])
    error_message = "Subscription roles must match the enterprise root."
  }
}
run "wrong_scope" {
  command = plan
  variables { order = { prefix = "care", environment = "dev", billing_scope = "/subscriptions/incorrect", ticket = "CHG123456", confirmation = "create-five-care-dev" } }
  expect_failures = [var.order]
}
run "wrong_environment" {
  command = plan
  variables { order = { prefix = "care", environment = "uat", billing_scope = "/providers/Microsoft.Billing/billingAccounts/123456/billingProfiles/ABCD-EFGH-IJK/invoiceSections/MNOP-QRST-UVW", ticket = "CHG123456", confirmation = "create-five-care-dev" } }
  expect_failures = [var.order]
}
run "unconfirmed" {
  command = plan
  variables { order = { prefix = "care", environment = "dev", billing_scope = "/providers/Microsoft.Billing/billingAccounts/123456/billingProfiles/ABCD-EFGH-IJK/invoiceSections/MNOP-QRST-UVW", ticket = "CHG123456", confirmation = "" } }
  expect_failures = [var.order]
}
run "missing_ticket" {
  command = plan
  variables { order = { prefix = "care", environment = "dev", billing_scope = "/providers/Microsoft.Billing/billingAccounts/123456/billingProfiles/ABCD-EFGH-IJK/invoiceSections/MNOP-QRST-UVW", ticket = "", confirmation = "create-five-care-dev" } }
  expect_failures = [var.order]
}
run "bad_prefix" {
  command = plan
  variables { order = { prefix = "--", environment = "dev", billing_scope = "/providers/Microsoft.Billing/billingAccounts/123456/billingProfiles/ABCD-EFGH-IJK/invoiceSections/MNOP-QRST-UVW", ticket = "CHG123456", confirmation = "create-five-care-dev" } }
  expect_failures = [var.order]
}
run "reject_tenant_id" {
  command = plan
  variables { tenant_id = "bad" }
  expect_failures = [var.tenant_id]
}
run "reject_bootstrap_subscription" {
  command = plan
  variables { bootstrap_subscription = "bad" }
  expect_failures = [var.bootstrap_subscription]
}
run "wrong_namespace" {
  command = plan
  variables { order = { prefix = "care", environment = "dev", ticket = "CHG123456", confirmation = "create-five-care-dev", billing_scope = "/providers/MicrosoftXBilling/billingAccounts/123456/billingProfiles/ABCD-EFGH-IJK/invoiceSections/MNOP-QRST-UVW" } }
  expect_failures = [var.order]
}
