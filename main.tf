terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "4.66.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "3.8.1"
    }
  }
}

provider "azurerm" {
  features {}
  subscription_id = "*********************************************************"
}

resource "random_integer" "ri" {
  min = 10000
  max = 99999
}

resource "azurerm_resource_group" "arg" {
  name     = "TaskBoardRG-${random_integer.ri.result}"
  location = "Poland Central"
}

resource "azurerm_service_plan" "asp" {
  name                = "task-board-plan-${random_integer.ri.result}"
  resource_group_name = azurerm_resource_group.arg.name
  location            = azurerm_resource_group.arg.location
  os_type             = "Linux"
  sku_name            = "F1"
}

resource "azurerm_linux_web_app" "alwa" {
  name                = "task-board-app-${random_integer.ri.result}"
  resource_group_name = azurerm_resource_group.arg.name
  location            = azurerm_resource_group.arg.location
  service_plan_id     = azurerm_service_plan.asp.id

  site_config {
    application_stack {
      dotnet_version = "6.0"
    }
    always_on = false
  }

  connection_string {
    name  = "DefaultConnection"
    type  = "SQLAzure"
    value = "Data Source=tcp:${azurerm_mssql_server.amssqls.name}.database.windows.net,1433;Initial Catalog=${azurerm_mssql_database.amssqldb.name};User ID=${azurerm_mssql_server.amssqls.administrator_login};Password=${azurerm_mssql_server.amssqls.administrator_login_password};Trusted_Connection=False;MultipleActiveResultSets=True;"
  }
}

resource "azurerm_mssql_server" "amssqls" {
  name                         = "task-board-sql-server-${random_integer.ri.result}"
  resource_group_name          = azurerm_resource_group.arg.name
  location                     = azurerm_resource_group.arg.location
  version                      = "12.0"
  administrator_login          = "******"
  administrator_login_password = "******"
}

resource "azurerm_mssql_database" "amssqldb" {
  name                 = "task-board-db-${random_integer.ri.result}"
  server_id            = azurerm_mssql_server.amssqls.id
  collation            = "SQL_Latin1_General_CP1_CI_AS"
  license_type         = "LicenseIncluded"
  sku_name             = "S0"
  zone_redundant       = false
  storage_account_type = "Local"

  # prevent the possibility of accidental data loss
  lifecycle {
    prevent_destroy = true #false
  }
}

resource "azurerm_mssql_firewall_rule" "amssqlsfr" {
  name             = "FirewallRule-${random_integer.ri.result}"
  server_id        = azurerm_mssql_server.amssqls.id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
}

resource "azurerm_app_service_source_control" "aassc" {
  app_id                 = azurerm_linux_web_app.alwa.id
  repo_url               = "https://github.com/ttsaryanski/task03.1"
  branch                 = "main"
  use_manual_integration = true
}
