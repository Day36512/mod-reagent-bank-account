// SPDX-License-Identifier: AGPL-3.0-or-later
#ifndef AZEROTHCORE_REAGENTBANKACCOUNT_H
#define AZEROTHCORE_REAGENTBANKACCOUNT_H

#include "Define.h"

#include <cstdint>

// The addon has a fixed number of rows. Keep this in sync with ROW_COUNT in ReagentBankUI.lua.
static constexpr uint32 MAX_REAGENT_BANK_ITEMS_PER_PAGE = 15;
static constexpr uint32 DEFAULT_REAGENT_BANK_ITEMS_PER_PAGE = MAX_REAGENT_BANK_ITEMS_PER_PAGE;

extern uint32 g_reagentBankMaxItemsPerPage;
extern bool g_accountWideReagentBank;
extern bool g_reagentBankEnabled;

#endif // AZEROTHCORE_REAGENTBANKACCOUNT_H
