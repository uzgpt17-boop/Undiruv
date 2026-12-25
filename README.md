# UNDIRUV PRO

Uzbek-language debt collection and customer portfolio management app.

## Current stack

- Static responsive frontend: `index.html`
- Supabase Auth + PostgreSQL + RLS + RPC
- Supabase Edge Function: `manage-employees`
- Excel parsing/export: SheetJS
- Hosting: Vercel

## Application URL

Production alias: https://undiruv-pro-thesanjar.vercel.app

## Supabase project

Project ref: `uxdecunmivoynvikubjv`

Project URL: https://uxdecunmivoynvikubjv.supabase.co

The browser app uses only the Supabase publishable key. Never put the service-role key in frontend source, GitHub, or Vercel static assets.

## Roles

- `super_admin`: manage employees, import portfolio, view reports and audit log, assign collectors, record payments and accept handovers.
- `collector`: see assigned customers, record collections, submit collected payments to cashier.
- `cashier`: inspect incoming handovers, accept received money and review payments/customers.

Employee sign-in uses the employee login name. Internally the Auth email is `<login>@undiruv.local`. Passwords must be at least 10 characters.

## Excel portfolio mapping

The importer reads the first worksheet by **column position**, not duplicate header names:

| Excel column | Database field |
| --- | --- |
| A | `contract_id` (unique contract identifier) |
| B | `category` |
| C | `customer_name` |
| D | `contract_date` |
| E | `products` |
| F | `overdue_months` |
| G | `schedule_debt` |
| H | `current_debt` |
| I | `monthly_payment` |
| J | employee name, mapped to an active collector login |
| K + L | combined source notes |
| M | `address` |
| N | `phone_numbers` |

Rows are uploaded in batches of 500. Existing contracts are matched by `contract_id` and updated; new contracts are inserted. If an employee name is not mapped, existing assignment is preserved on update and new records remain unassigned.

## Important backend RPCs

- `search_customers`
- `get_collection_dashboard`
- `record_customer_payment`
- `create_cash_handover`
- `accept_cash_handover`
- `import_portfolio_batch`

## Edge Function deployment

The deployed function source is in `supabase/functions/manage-employees/index.ts`.

Required server-side Supabase secrets are managed in the Supabase Edge Function environment:
- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY`

Never commit those secret values.

## Deployment

The current Vercel project receives source uploads directly. GitHub-to-Vercel automatic deployment is not connected yet because the Vercel account needs its GitHub Login Connection authorized. After connecting GitHub in Vercel, link repository `uzgpt17-boop/Undiruv` on branch `main` to enable automatic deployments.

## Operational notes

- First Super Admin is already provisioned in the live Supabase project. Do not run the bootstrap flow again.
- The portfolio/customer tables are currently empty. Import the approved Excel portfolio from the app's Excel Portfel section.
- Before production use, run a full role-based end-to-end test with separate collector and cashier accounts and review Supabase security warnings.
