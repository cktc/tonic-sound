# Tonic Sound - User Stories

> **Purpose:** This document describes the current functionality of Tonic Sound through user stories, serving as a reference for understanding the app's capabilities.
>
> **Last Updated:** 2025-12-23
> **App Version:** 1.0.4

---

## Overview

**Tonic** is a sound therapy application for sleep and focus that uses real-time algorithmic noise generation to create personalized sonic remedies. The app uses a Victorian apothecary metaphor where sounds are "remedies" that users can "dispense" (play) at custom strength and duration settings.

### Core Screens
1. **Counter** (Home) - Main playback interface with the "Tonic Bottle" control
2. **Dispensary** - Sound library browser with Tonics and Botanicals tabs
3. **Lab Notes** - Settings and app information

### Sound Catalog
- **Tonics (Generated Noise):** Bright (White), Rest (Pink), Focus (Brown)
- **Botanicals (Nature Ambience):** Rain, Ocean, Wind

---

## 1. Onboarding & First-Time Experience

### 1.1 Sound-First Tuning Flow

| ID | User Story |
|----|------------|
| **OB-001** | As a new user, I want to immediately hear a sound when I start onboarding, so that I can begin relaxing right away instead of filling out forms. |
| **OB-002** | As a new user, I want to select my goal (Sleep / Focus / Unwind), so that the app recommends an appropriate sound for my needs. |
| **OB-003** | As a new user, I want to hear the recommended sound change based on my goal selection, so that I can confirm it's the right fit for me. |
| **OB-004** | As a new user, I want to sample and confirm my sound choice, so that I'm happy with my selection before proceeding. |
| **OB-005** | As a new user, I want to adjust the volume during onboarding, so that I start with a comfortable listening level. |
| **OB-006** | As a new user, I want a smooth transition to the main app after completing tuning, so that the experience feels cohesive. |
| **OB-007** | As a new user, I want my tuning preferences saved, so that I don't have to reconfigure them on future app launches. |

### 1.2 Skip & Contextual Re-engagement

| ID | User Story |
|----|------------|
| **OB-008** | As an impatient user, I want to skip onboarding, so that I can explore the app immediately without completing setup. |
| **OB-009** | As a user who skipped onboarding, I want to be prompted to complete tuning after my first playback session, so that I can personalize my experience when I'm ready. |
| **OB-010** | As a user, I want the option to dismiss the contextual quiz prompt, so that I can continue without personalization if I prefer. |

---

## 2. Sound Playback

### 2.1 Core Playback Controls

| ID | User Story |
|----|------------|
| **PB-001** | As a user, I want to tap the bottle to start playback, so that I can begin my sound therapy session with a single interaction. |
| **PB-002** | As a user, I want to tap the bottle while playing to pause, so that I can temporarily stop the sound without losing my session. |
| **PB-003** | As a user, I want to tap the bottle while paused to resume, so that I can continue from where I left off. |
| **PB-004** | As a user, I want to long-press the bottle to stop playback completely, so that I can end my session and reset the timer. |
| **PB-005** | As a user, I want to see a visual indication of the current playback state (idle/playing/paused), so that I know what action is available. |
| **PB-006** | As a user, I want to see the remaining time on my dosage, so that I know how much longer my session will last. |

### 2.2 Automated Playback Behavior

| ID | User Story |
|----|------------|
| **PB-007** | As a user, I want playback to automatically stop after my selected dosage duration, so that the sound doesn't continue indefinitely. |
| **PB-008** | As a user, I want the sound to gradually fade out during the last 5 minutes, so that the ending feels gentle rather than abrupt. |
| **PB-009** | As a user, I want playback to continue when I switch to another app, so that I can use other apps while listening. |
| **PB-010** | As a user, I want playback to continue when my screen locks, so that I can fall asleep without keeping my screen on. |

### 2.3 Background & Lock Screen

| ID | User Story |
|----|------------|
| **BG-001** | As a user, I want to see playback controls on my lock screen, so that I can pause/play without unlocking my phone. |
| **BG-002** | As a user, I want to see the currently playing sound name on the lock screen, so that I know what's playing. |
| **BG-003** | As a user, I want other app audio to automatically lower when Tonic plays, so that the sound therapy isn't disrupted. |

---

## 3. Sound Selection (Dispensary)

### 3.1 Browsing Sounds

| ID | User Story |
|----|------------|
| **DS-001** | As a user, I want to browse available sounds in a grid layout, so that I can see all options at a glance. |
| **DS-002** | As a user, I want sounds organized into Tonics (generated) and Botanicals (nature) tabs, so that I can find the type of sound I prefer. |
| **DS-003** | As a user, I want to see each sound's name and description, so that I understand what each sound offers. |
| **DS-004** | As a user, I want to see a visual indicator on the currently selected sound, so that I know which one is active. |

### 3.2 Selecting Sounds

| ID | User Story |
|----|------------|
| **DS-005** | As a user, I want to tap a sound card to select it, so that I can quickly choose a new sound. |
| **DS-006** | As a user, I want to be automatically navigated to the Counter screen after selecting a sound, so that I can immediately start playback. |
| **DS-007** | As a user, I want the new sound to start playing immediately if I was already in a session, so that I can seamlessly switch sounds. |
| **DS-008** | As a user, I want my last selected sound (per category) to be remembered, so that the app defaults to my preferences. |

---

## 4. Strength (Volume) Control

### 4.1 Basic Volume Control

| ID | User Story |
|----|------------|
| **ST-001** | As a user, I want to adjust the sound strength using a slider, so that I can find a comfortable listening level. |
| **ST-002** | As a user, I want my strength setting to be remembered between sessions, so that I don't have to readjust every time. |
| **ST-003** | As a user, I want to use my phone's hardware volume buttons to control strength, so that I can adjust without looking at the screen. |
| **ST-004** | As a user, I want the on-screen slider to reflect changes made with hardware buttons, so that the UI stays in sync. |

### 4.2 Volume Safety

| ID | User Story |
|----|------------|
| **ST-005** | As a user, I want visual feedback on the slider showing safe/moderate/high volume levels, so that I'm aware of potential hearing impact. |
| **ST-006** | As a user, I want to see a warning when I select a high volume level before playing, so that I can make an informed decision. |
| **ST-007** | As a user, I want the option to proceed with high volume after acknowledging the warning, so that I'm not prevented from my choice. |
| **ST-008** | As a user, I want to see a persistent warning indicator when using high volume, so that I'm reminded of the elevated level. |

---

## 5. Dosage (Duration) Control

| ID | User Story |
|----|------------|
| **DG-001** | As a user, I want to select from preset dosage durations (15, 30, 60, 120, 480 minutes), so that I can choose how long my session lasts. |
| **DG-002** | As a user, I want to adjust dosage before starting playback, so that I can plan my session length. |
| **DG-003** | As a user, I want the dosage selector to be locked during playback, so that I don't accidentally change my session length. |
| **DG-004** | As a user, I want my dosage preference to be remembered, so that I don't have to reselect every time. |
| **DG-005** | As a user, I want an "overnight" option (8 hours), so that I can fall asleep without the sound stopping prematurely. |

---

## 6. Settings (Lab Notes)

### 6.1 Information Display

| ID | User Story |
|----|------------|
| **ST-009** | As a user, I want to see the app version, so that I know which version I'm using. |
| **ST-010** | As a user, I want to read about the app's philosophy, so that I understand the product vision. |

### 6.2 Re-Personalization

| ID | User Story |
|----|------------|
| **ST-011** | As a user, I want to retake the consultation/tuning, so that I can update my preferences if my needs change. |
| **ST-012** | As a user, I want to confirm before retaking consultation, so that I don't accidentally restart the process. |

### 6.3 Data Management

| ID | User Story |
|----|------------|
| **ST-013** | As a user, I want to reset all my data, so that I can start fresh if desired. |
| **ST-014** | As a user, I want to confirm before resetting data, so that I don't accidentally lose my preferences. |

---

## 7. Navigation

| ID | User Story |
|----|------------|
| **NV-001** | As a user, I want a bottom navigation bar to switch between Counter, Dispensary, and Lab Notes, so that I can easily access all areas. |
| **NV-002** | As a user, I want haptic feedback when tapping navigation items, so that interactions feel responsive. |
| **NV-003** | As a user, I want the Counter screen to be my default landing page, so that I can start playback quickly. |

---

## 8. Visual & Audio Feedback

| ID | User Story |
|----|------------|
| **VF-001** | As a user, I want to see an atmospheric glow effect around the bottle when playing, so that the interface feels alive. |
| **VF-002** | As a user, I want a dark, elegant theme (Victorian apothecary aesthetic), so that the app feels calming and premium. |
| **VF-003** | As a user, I want smooth animations between states, so that transitions feel polished. |
| **VF-004** | As a user, I want haptic feedback on button taps, so that interactions feel tactile. |

---

## Technical Capabilities (Non-User-Facing)

### Audio Generation
- Real-time PCM synthesis at 44.1kHz mono
- 6 distinct sound generators (White, Pink, Brown, Rain, Ocean, Wind)
- Algorithmic generation (no audio files required)
- Crossfading when switching sounds during playback

### Data Persistence
- User preferences saved locally via Hive
- Playback session history recorded
- Quiz/tuning responses stored

### Analytics (Mixpanel)
- Acquisition funnel: app_installed, app_opened
- Retention tracking: session_started, first_playback_completed
- Onboarding funnel: tuning_started → goal_selected → sound_confirmed → completed
- Playback events: started, paused, resumed, stopped (with duration)
- Engagement: sound_selected, strength_adjusted, dosage_changed

---

## User Journey Summary

```
┌─────────────────────────────────────────────────────────────────┐
│                        NEW USER FLOW                            │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  1. App Launch                                                  │
│       ↓                                                         │
│  2. Tuning Onboarding (sound plays immediately)                 │
│       ↓                                                         │
│  3. Select Goal (Sleep/Focus/Unwind)                           │
│       ↓                                                         │
│  4. Confirm Sound (hear recommendation)                         │
│       ↓                                                         │
│  5. Adjust Volume                                               │
│       ↓                                                         │
│  6. Enter Main App → Counter Screen                            │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────┐
│                      RETURNING USER FLOW                        │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  1. App Launch → Counter Screen (with saved preferences)        │
│       ↓                                                         │
│  2. Optionally adjust Strength/Dosage                          │
│       ↓                                                         │
│  3. Tap Bottle to Play                                          │
│       ↓                                                         │
│  4. Sound plays until dosage complete (fades out last 5 min)   │
│                                                                 │
│  Alternative: Navigate to Dispensary to change sound            │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

---

## Story Count Summary

| Category | Count |
|----------|-------|
| Onboarding | 10 |
| Playback | 10 |
| Background Audio | 3 |
| Dispensary | 8 |
| Strength Control | 8 |
| Dosage Control | 5 |
| Settings | 6 |
| Navigation | 3 |
| Visual/Audio Feedback | 4 |
| **Total** | **57** |

---

## Appendix: Sound Specifications

### Tonics (Generated Noise)
| Name | Type | Description | Use Case |
|------|------|-------------|----------|
| Bright | White Noise | Flat frequency spectrum | Clarity & Focus |
| Rest | Pink Noise | -3dB/octave rolloff | Deep Sleep |
| Focus | Brown Noise | -6dB/octave rolloff | Calm Concentration |

### Botanicals (Nature Ambience)
| Name | Type | Description | Use Case |
|------|------|-------------|----------|
| Rain | Synthetic | Layered pink noise + droplet impulses | Relaxation |
| Ocean | Synthetic | Brown + pink noise with wave LFOs | Meditation |
| Wind | Synthetic | Stacked noise with amplitude modulation | Ambient focus |

---

*This document is auto-generated based on codebase analysis and should be updated when new features are implemented.*
