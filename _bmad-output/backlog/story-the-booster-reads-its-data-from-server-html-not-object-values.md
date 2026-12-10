---
id: story-the-booster-reads-its-data-from-server-html-not-object-values
type: story
title: "The booster reads its bank, market and held capsule from server HTML, not Stimulus Object values"
parent: none
covers: []
after: []
assignee: ""
refined: false
hitl: false
risk: medium
estimate: ""
---

# The booster reads its bank, market and held capsule from server HTML, not Stimulus Object values

## Description

The architecture's frontend decision allows a Stimulus `Object` value only for string templates (`strings`). The booster root controller still receives three data payloads as JSON `Object` values: `market`, `bank` and `held`. `held` (pack, cards, tier counts) is the same payload `boosters#show` answers as JSON and the opening pipeline reads, so the screen state is fed by JSON the server serialises rather than by the HTML it renders.

The author decided on 2026-12-09 to convert these too. It was skipped from the small frontend rules batch because it needs a new server render of the held capsule and a rewrite of how the booster state module takes its input.

The deck editor's `Object` values are set aside with the deck rewrite on the lanes duel branch.

## Acceptance Criteria

1. **No data in Object values**
   **Given** the booster screen
   **When** reading its root element
   **Then** only `strings` is an `Object` value; the bank and market figures are `data-*` attributes or server-rendered elements, and the held capsule is a server-rendered `<template>` the controller clones
2. **Same opening**
   **Given** a player holding a capsule, opening it, revealing all, and opening the next
   **When** the booster system test and the controller's vitest tests run
   **Then** every step behaves as before
3. **One source for a held capsule**
   **Given** `boosters#show` and the page
   **When** a capsule is held
   **Then** both render it from the same server partial, and no JSON shape of the capsule survives unless a native client still reads it

## Boundaries

- Do not touch duel or deck code.
- `script/check_markup_apis` and `script/check_screen_boundaries` must stay green.
