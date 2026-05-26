# Manual UAT Checklist (Phoenix vs Legacy MVP)

Use this checklist to validate parity before removing `legacy_react_mvp/`.

## Auth

- [ ] Open `/login`
- [ ] Google login succeeds
- [ ] Refresh session keeps user logged in
- [ ] Sign out redirects to `/login`

## Wheel

- [ ] Cuisine list displays correctly
- [ ] Spin takes ~4 seconds
- [ ] Winner result appears in bottom-sheet
- [ ] Winner updates current user `last_food` and `last_cuisine`
- [ ] Restaurant suggestions render with map links

## Matching

- [ ] Nearby candidates display
- [ ] Send request works
- [ ] Accept request creates accepted state + chat room
- [ ] Unmatch removes relationship
- [ ] Incoming/accepted/outgoing sections show real data

## Chat

- [ ] Chat room list shows last message and updated ordering
- [ ] Send text message works
- [ ] Send map message works
- [ ] AI suggestion panel loads suggestions
- [ ] Real-time updates appear in active chat

## Journal

- [ ] Journal sorted newest-first
- [ ] Add-entry modal opens/closes smoothly
- [ ] Save entry with rating/notes/match-name/photo URL
- [ ] Delete entry works with ownership check

## Visual/UX

- [ ] Bottom tab navigation works on all screens
- [ ] Vietnamese copy is consistent
- [ ] Motion/transitions feel smooth on modals/cards
- [ ] Mobile-first layout behavior is acceptable

## Sign-off

- [ ] UAT executed by: __________________
- [ ] Date: __________________
- [ ] Notes / regressions: __________________
