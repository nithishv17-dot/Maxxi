package com.reprage.reprage

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class StreakWidgetProvider : HomeWidgetProvider() {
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

                val assetName = widgetData.getString("widget_asset", "")

                // 1. Locked 20dp Rounded Container Background (themed per level)
                val bgResId = when {
                    isCompletedToday || level == 0 -> R.drawable.widget_background_completed
                    level == 1 -> R.drawable.widget_background_level1
                    level == 2 -> R.drawable.widget_background_level2
                    level == 3 -> R.drawable.widget_background_level3
                    level == 4 -> R.drawable.widget_background_level4
                    level == 5 -> R.drawable.widget_background_level5
                    level == 6 -> R.drawable.widget_background_level6
                    else -> R.drawable.widget_rounded_background
                }
                setInt(R.id.widget_container, "setBackgroundResource", bgResId)

                // 2. Fixed Level Image: Set artwork for the current level/completion state
                val drawableResId = when {
                    isCompletedToday || level == 0 -> R.drawable.max_completed
                    level == 1 -> R.drawable.max_level_1
                    level == 2 -> R.drawable.max_level_2
                    level == 3 -> R.drawable.max_level_3
                    level == 4 -> R.drawable.max_level_4
                    level == 5 -> R.drawable.max_level_5
                    level == 6 -> R.drawable.max_level_6
                    else -> {
                        if (!assetName.isNullOrEmpty()) {
                            val resId = context.resources.getIdentifier(
                                assetName,
                                "drawable",
                                context.packageName
                            )
                            if (resId != 0) resId else R.drawable.max_level_1
                        } else {
                            R.drawable.max_level_1
                        }
                    }
                }
                setImageViewResource(R.id.widget_level_image, drawableResId)

                // 3. Dynamic Streak Count & Fire Symbol (top-center, transparent background)
                setTextViewText(R.id.widget_fire_symbol, "🔥")
                setTextViewText(R.id.widget_streak_count, streakCount.toString())
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
