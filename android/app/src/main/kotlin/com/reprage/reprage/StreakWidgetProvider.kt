package com.reprage.reprage

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.os.Bundle
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class StreakWidgetProvider : HomeWidgetProvider() {
    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        onUpdate(context, appWidgetManager, intArrayOf(appWidgetId))
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.streak_widget).apply {
                // Tapping anywhere on the widget launches the app directly to the workout logging flow
                val pendingIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("reprage://log_workout")
                )
                setOnClickPendingIntent(R.id.widget_container, pendingIntent)

                val streakCount = if (widgetData.contains("streak_count")) {
                    widgetData.getInt("streak_count", 0)
                } else {
                    widgetData.getInt("widget_streak_count", 0)
                }

                val level = if (widgetData.contains("level")) {
                    widgetData.getInt("level", 1)
                } else {
                    widgetData.getInt("widget_level", 1)
                }

                val isCompletedToday = if (widgetData.contains("is_completed_today")) {
                    widgetData.getBoolean("is_completed_today", false)
                } else {
                    widgetData.getBoolean("widget_is_completed_today", false)
                }

                // Safe/Completed State (0) + 5 Escalation Levels (1..5)
                val effectiveLevel = if (isCompletedToday || level == 0) {
                    0
                } else {
                    level.coerceIn(1, 5)
                }

                // 1. Large pill-style rounded clipping outline (24dp / ~42px)
                val containerBgResId = when (effectiveLevel) {
                    0 -> R.drawable.widget_background_completed
                    1 -> R.drawable.widget_background_level1
                    2 -> R.drawable.widget_background_level2
                    3 -> R.drawable.widget_background_level3
                    4 -> R.drawable.widget_background_level4
                    5 -> R.drawable.widget_background_level5
                    else -> R.drawable.widget_rounded_background
                }
                setInt(R.id.widget_container, "setBackgroundResource", containerBgResId)

                // 2. Base Background Layer (centerCrop; Levels 3-5 map to level_3_bg..level_5_bg)
                val bgAssetName = widgetData.getString("widget_bg_asset", "")
                val bgResId = resolveDrawable(
                    context,
                    bgAssetName,
                    when (effectiveLevel) {
                        0 -> R.drawable.bg_level_0
                        1 -> R.drawable.bg_level_1
                        2 -> R.drawable.bg_level_2
                        3 -> R.drawable.level_3_bg
                        4 -> R.drawable.level_4_bg
                        else -> R.drawable.level_5_bg
                    }
                )
                setImageViewResource(R.id.widget_bg_image, bgResId)

                // 3. Right-Aligned Character Layer (fitEnd without head clipping or distortion)
                val chAssetName = widgetData.getString("widget_character_asset", "")
                val chResId = resolveDrawable(
                    context,
                    chAssetName,
                    when (effectiveLevel) {
                        0 -> R.drawable.ch_level_0
                        1 -> R.drawable.ch_level_1
                        2 -> R.drawable.ch_level_2
                        3 -> R.drawable.ch_level_3
                        4 -> R.drawable.ch_level_4
                        else -> R.drawable.ch_level_5
                    }
                )
                setImageViewResource(R.id.widget_character_image, chResId)

                // 4. Dynamic Caption (Middle-Left), Streak Count & Flame Icon (Top-Center)
                val fallbackCaption = when (effectiveLevel) {
                    0 -> "Streak Safe!"
                    1 -> "Complete streak early"
                    2 -> "Still waiting..."
                    3 -> "Are we going?"
                    4 -> "YOU PROMISED!"
                    else -> "GO TO THE GYM NOW!"
                }
                val statusText = widgetData.getString("widget_status_text", null)
                    ?.takeIf { it.isNotBlank() } ?: fallbackCaption

                val flameResId = if (effectiveLevel == 0) {
                    R.drawable.ic_streak_flame_active
                } else {
                    R.drawable.ic_streak_flame_incomplete
                }

                setTextViewText(R.id.widget_status_text, statusText)
                setImageViewResource(R.id.widget_fire_symbol, flameResId)
                setTextViewText(R.id.widget_streak_count, streakCount.toString())
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }

    private fun resolveDrawable(
        context: Context,
        resourceName: String?,
        fallbackResId: Int
    ): Int {
        if (!resourceName.isNullOrBlank()) {
            val resId = context.resources.getIdentifier(
                resourceName,
                "drawable",
                context.packageName
            )
            if (resId != 0) return resId
        }
        return fallbackResId
    }
}
