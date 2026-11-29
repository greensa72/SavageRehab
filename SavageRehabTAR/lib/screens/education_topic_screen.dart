import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';

import 'package:savage_rehab_for_concussion/app_state.dart';
import 'package:savage_rehab_for_concussion/theme.dart';

class EducationTopicScreen extends StatefulWidget {
  final String topicId;

  const EducationTopicScreen({super.key, required this.topicId});

  @override
  State<EducationTopicScreen> createState() => _EducationTopicScreenState();
}

class _EducationTopicScreenState extends State<EducationTopicScreen> {
  final PageController _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final topic = context.read<AppState>().articles.firstWhere(
          (a) => a.id == widget.topicId,
          orElse: () => Article(id: 'unknown', title: 'Education', content: ''),
        );

    final cards = EducationTopicContent.cardsForTopic(widget.topicId, title: topic.title, microcopy: topic.content);

    return Scaffold(
      appBar: AppBar(title: Text(topic.title)),
      body: SafeArea(
        child: Padding(
          padding: AppSpacing.paddingXl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Swipe through',
                style: context.textStyles.titleMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  physics: const BouncingScrollPhysics(),
                  itemCount: cards.length,
                  onPageChanged: (p) => setState(() => _page = p),
                  itemBuilder: (context, index) {
                    final c = cards[index];
                    return _EducationCard(title: c.title, body: c.body, icon: c.icon, imageAsset: c.imageAsset);
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              _EducationDots(count: cards.length, page: _page),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _page == 0
                          ? null
                          : () => _controller.previousPage(duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: theme.colorScheme.primary, width: 2),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text('Back', style: context.textStyles.titleMedium?.copyWith(color: theme.colorScheme.primary)),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        if (_page >= cards.length - 1) {
                          context.pop();
                          return;
                        }
                        _controller.nextPage(duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.colorScheme.primary,
                        foregroundColor: theme.colorScheme.onPrimary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text(
                        _page >= cards.length - 1 ? 'Done' : 'Next',
                        style: context.textStyles.titleMedium?.copyWith(color: theme.colorScheme.onPrimary, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        ),
      ),
    );
  }
}

class _EducationCard extends StatelessWidget {
  final String title;
  final String body;
  final IconData icon;
  final String? imageAsset;

  const _EducationCard({required this.title, required this.body, required this.icon, required this.imageAsset});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6),
      padding: AppSpacing.paddingXl,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (imageAsset != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Image.asset(imageAsset!, fit: BoxFit.cover),
              ),
            ),
          if (imageAsset != null) const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Container(
                padding: AppSpacing.paddingLg,
                decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, shape: BoxShape.circle),
                child: Icon(icon, color: theme.colorScheme.primary, size: 28),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Text(
                  title,
                  style: context.textStyles.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          // Allow long content without RenderFlex overflow (black/yellow banner).
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 18),
                physics: const BouncingScrollPhysics(),
                child: Text(body, style: context.textStyles.bodyLarge?.copyWith(height: 1.5)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EducationDots extends StatelessWidget {
  final int count;
  final int page;

  const _EducationDots({required this.count, required this.page});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (int i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 5),
            height: 10,
            width: i == page ? 28 : 10,
            decoration: BoxDecoration(
              color: i == page ? theme.colorScheme.primary : theme.colorScheme.outline.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
      ],
    );
  }
}

class EducationTopicCard {
  final String title;
  final String body;
  final IconData icon;
  final String? imageAsset;

  const EducationTopicCard({required this.title, required this.body, required this.icon, this.imageAsset});
}

class EducationTopicContent {
  static List<EducationTopicCard> cardsForTopic(String topicId, {required String title, required String microcopy}) {
    final data = _educationTopicData[topicId];
    if (data == null) {
      return [
        EducationTopicCard(title: 'Quick summary', body: microcopy.isEmpty ? title : microcopy, icon: Icons.menu_book_rounded, imageAsset: _imgBrain),
        const EducationTopicCard(
          title: 'App explanation',
          body: 'This topic is in the library now, and we will keep expanding the full slide deck and scripts. For today: read the summary, then do a small dose of activity and track how you feel.',
          icon: Icons.auto_awesome,
          imageAsset: _imgWalk,
        ),
        const EducationTopicCard(
          title: 'Key idea',
          body: 'Small steps, consistent days, and symptom-limited progress tend to work best.',
          icon: Icons.lightbulb_rounded,
          imageAsset: _imgWalk,
        ),
        const EducationTopicCard(
          title: 'Video script (45-60s)',
          body: 'Script coming soon. For now: keep the goal simple - steady progress without big spikes.',
          icon: Icons.play_circle_fill_rounded,
          imageAsset: _imgBrain,
        ),
      ];
    }

    return [
      EducationTopicCard(title: 'Quick summary', body: data.microcopy, icon: data.icon, imageAsset: data.imageAsset),
      EducationTopicCard(title: 'App explanation', body: data.explanation, icon: Icons.menu_book_rounded, imageAsset: data.imageAsset),
      EducationTopicCard(title: 'Key idea', body: data.keyIdea, icon: Icons.lightbulb_rounded, imageAsset: data.imageAsset),
      EducationTopicCard(title: 'Video script (45-60s)', body: data.videoScript, icon: Icons.play_circle_fill_rounded, imageAsset: data.imageAsset),
    ];
  }
}

class _EducationTopicData {
  const _EducationTopicData({required this.microcopy, required this.explanation, required this.keyIdea, required this.videoScript, required this.icon, required this.imageAsset});
  final String microcopy;
  final String explanation;
  final String keyIdea;
  final String videoScript;
  final IconData icon;
  final String imageAsset;
}

const _imgBrain = 'assets/images/concussion_brain_injury_simple_illustration_blue_1774819365276.jpg';
const _imgVest = 'assets/images/inner_ear_vestibular_system_illustration_turquoise_1774819365905.png';
const _imgWalk = 'assets/images/walking_rehabilitation_illustration_green_1774819366969.png';
const _imgBalance = 'assets/images/balance_exercise_tandem_stance_illustration_blue_1774819367684.jpg';

const Map<String, _EducationTopicData> _educationTopicData = {
  'edu_concussion': _EducationTopicData(
    microcopy:
        'A concussion is a temporary brain injury where brain cells get stretched and out of sync. Your brain is not broken; it is temporarily dysregulated and can recover.',
    explanation:
        'A concussion is a mild brain injury caused by a hit, fall, or rapid movement that makes your brain shift inside your skull. This movement can stretch tiny brain cells (axons), which are responsible for communication between brain regions.\n\nThis creates a temporary chemical imbalance: your brain uses more energy than usual while having a harder time delivering that energy where it is needed. That is why symptoms like headaches, brain fog, dizziness, or fatigue can show up.\n\nThe good news: your brain is not permanently damaged. It is temporarily out of rhythm, and most people recover fully with the right balance of rest and gradual activity.',
    keyIdea: 'Think out-of-rhythm, not broken. The goal is calm, gradual retraining.',
    videoScript:
        'A concussion is a mild brain injury, but that does not mean it is insignificant.\n\nIt happens when your brain moves quickly inside your skull, like during a hit, fall, or sudden stop. This motion can stretch tiny brain cells called axons, which help different parts of your brain communicate.\n\nAt the same time, your brain releases a surge of chemicals and uses more energy than usual, but cannot deliver that energy as efficiently.\n\nThat is why you might feel headaches, dizziness, brain fog, or fatigue.\n\nBut here is the most important part: your brain is not broken. It is temporarily out of rhythm.\n\nWith the right balance of rest and gradual activity, most people recover fully.',
    icon: Icons.psychology_rounded,
    imageAsset: _imgBrain,
  ),
  'edu_active_rehab': _EducationTopicData(
    microcopy:
        'Your brain recovers best through use, not avoidance. Targeted rehab helps restore regulation and reconnect systems like vision, balance, and movement.',
    explanation:
        'Targeted rehab helps restore blood flow regulation, reconnect brain systems (vision, balance, movement), and reduce overactive stress responses.\n\nThis includes aerobic exercise, vestibular and vision therapy, balance training, and gradual return to real-life tasks.\n\nThe goal is not just symptom reduction; it is getting you back to full independence and confidence.',
    keyIdea: 'The right amount of challenge helps. Avoid both extremes: too little and too much.',
    videoScript:
        'Your brain recovers best through use, not avoidance.\n\nTargeted rehab helps restore blood flow regulation, reconnect systems like vision, balance, and movement, and reduce an overactive stress response.\n\nThat is why your plan includes aerobic exercise, vestibular and vision work, and balance training.\n\nThe goal is not just fewer symptoms. It is full independence and confidence.\n\nSmall, consistent doses that stay within your limits tend to work better than resting too much or pushing too hard.',
    icon: Icons.trending_up_rounded,
    imageAsset: _imgWalk,
  ),
  'edu_recovery_time': _EducationTopicData(
    microcopy: 'Most people recover in 2 to 4 weeks. Progress is not perfectly linear; small, steady improvements matter most.',
    explanation:
        'Most people start feeling better within 1 to 2 weeks and fully recover within 2 to 4 weeks. Some symptoms may last longer, especially if recovery is not well-paced.\n\nRecovery is not perfectly linear. It is normal to have good days and bad days. Gradual, guided activity often helps the brain recover faster than complete rest.\n\nThink of recovery like rebuilding tolerance: small, steady increases help your brain relearn efficient regulation.',
    keyIdea: 'Trend over time matters more than any one day. Adjust and keep going.',
    videoScript:
        'Most people start feeling better within one to two weeks and recover fully within about two to four weeks.\n\nBut recovery is not perfectly linear.\n\nYou might have good days and bad days, and that is normal.\n\nWhat matters most is your overall trend over time.\n\nResearch shows that people who gradually return to activity tend to recover faster than those who rest too much or push too hard.\n\nThink of recovery like building tolerance: small, steady increases help your brain function efficiently again.',
    icon: Icons.schedule_rounded,
    imageAsset: _imgWalk,
  ),
  'edu_balance': _EducationTopicData(
    microcopy: 'Balance relies on vision, inner ear, and body awareness working together. Rehab retrains coordination so you feel steadier.',
    explanation:
        'Your balance system relies on three systems working together: vision, the vestibular system in the inner ear, and somatosensory input from your muscles and joints.\n\nA concussion can disrupt how these systems communicate, making you feel unsteady.\n\nBalance exercises help your brain coordinate these systems again over time.',
    keyIdea: 'Feeling off is common, and it is trainable.',
    videoScript:
        'Balance might feel off after a concussion because your brain relies on three systems working together: your eyes, your inner ear, and your body awareness.\n\nAfter a concussion, that communication can be less efficient, which makes you feel unsteady.\n\nThe good news is this system is very trainable.\n\nSpecific balance exercises help your brain reconnect these systems and improve stability over time.',
    icon: Icons.accessibility_new_rounded,
    imageAsset: _imgBalance,
  ),
  'edu_vision': _EducationTopicData(
    microcopy: 'If vision is blurry or strained, it is often the brain control system behind the eyes. Targeted exercises retrain it.',
    explanation:
        'After a concussion, your brain and eyes may not coordinate as smoothly. This affects focusing, tracking moving objects, and depth perception.\n\nOne key system is the vestibulo-ocular reflex (VOR), which keeps vision stable when your head moves.\n\nVisual and vestibular exercises help retrain this connection over time.',
    keyIdea: 'Gradual exposure plus the right exercises improves coordination.',
    videoScript:
        'If your vision feels blurry after a concussion, it is usually not your eyes. It is how your brain is controlling them.\n\nOne important system is the VOR, which stabilizes your vision when you move.\n\nAfter a concussion, this can be less efficient.\n\nThe good news is it can improve with gradual exposure and specific exercises.',
    icon: Icons.visibility_rounded,
    imageAsset: _imgVest,
  ),
  // For remaining topics, we will use the microcopy list content and a concise template.
  'edu_screen_time': _EducationTopicData(
    microcopy: 'Screens demand a lot from your brain and can worsen symptoms early on. Start small and gradually build tolerance.',
    explanation:
        'Screens require focus, eye tracking, and light processing. After a concussion, these systems can fatigue quickly.\n\nYou do not need to avoid screens completely. Start with short bouts and build up as tolerated.',
    keyIdea: 'Controlled exposure beats total avoidance.',
    videoScript:
        'Screens can feel especially difficult after a concussion because they require focusing, eye tracking, and processing light.\n\nYou do not need to avoid screens completely.\n\nStart with short sessions like five to ten minutes, and gradually increase as tolerance improves.',
    icon: Icons.phone_android_rounded,
    imageAsset: _imgBrain,
  ),

  'edu_return_to_play': _EducationTopicData(
    microcopy: 'You are ready when you can handle physical and mental activity without symptoms increasing. A step-by-step progression is the safest way back.',
    explanation:
        'You are ready to return when your brain can handle physical and mental stress without symptoms increasing.\n\nThis usually means you have progressed through activity stages, rebuilt endurance and coordination, and practiced real-life or sport/work-specific tasks.\n\nReturning too early increases risk of re-injury, but waiting too long can slow recovery. A step-by-step progression is the safest path.',
    keyIdea: 'Progress step-by-step so you can be confident and safe.',
    videoScript:
        'You are ready to return to play or work when your brain can handle activity without symptoms increasing.\n\nThat means you can exercise, think, and move through your day without setbacks.\n\nReturning too early increases risk, but waiting too long can slow recovery.\n\nThe safest approach is gradual progression, building back endurance, coordination, and confidence step by step.',
    icon: Icons.sports_rounded,
    imageAsset: _imgWalk,
  ),

  'edu_sleep': _EducationTopicData(
    microcopy: 'No - sleep helps your brain heal. More sleep early on is normal and supports recovery.',
    explanation:
        'Sleep is one of the most important parts of recovery. Older advice to avoid sleeping came from caution around severe brain bleeds, not typical concussions.\n\nAfter a concussion, your brain is in a higher-energy-demand state. Sleep helps restore energy, regulate neurotransmitters, and support healing. Poor sleep is linked to longer recovery and worse symptoms.\n\nPrioritize consistent, high-quality sleep.',
    keyIdea: 'Protect sleep. It supports healing and regulation.',
    videoScript:
        'You might have heard that you should not sleep too much after a concussion. That advice is outdated.\n\nSleep is one of the most important parts of recovery.\n\nAfter a concussion, your brain is working harder than usual to restore balance. Sleep helps restore energy and support healing.\n\nSo listen to your body - rest is part of the process.',
    icon: Icons.bedtime_rounded,
    imageAsset: _imgBrain,
  ),

  'edu_nutrition': _EducationTopicData(
    microcopy: 'Yes - your brain needs steady fuel to heal. Regular meals and hydration help stabilize energy and symptoms.',
    explanation:
        'Your brain depends on steady fuel to recover. After a concussion, energy demand goes up while energy use becomes less efficient.\n\nSkipping meals can worsen symptoms. Balanced meals support stability. Hydration helps maintain blood flow and brain function.\n\nThink of nutrition as daily fuel - what you eat today matters for how you feel today.',
    keyIdea: 'Consistent fuel and hydration helps your brain recover.',
    videoScript:
        'Nutrition plays a key role in brain recovery.\n\nAfter a concussion, your brain needs more energy but has a harder time using it efficiently.\n\nThat is why skipping meals or not staying hydrated can make symptoms worse.\n\nBalanced meals and hydration help keep your energy stable throughout the day.',
    icon: Icons.restaurant_rounded,
    imageAsset: _imgWalk,
  ),

  'edu_second_impact': _EducationTopicData(
    microcopy: 'Back-to-back concussions can slow recovery, but proper rehab greatly reduces long-term risk. Full recovery before returning is key.',
    explanation:
        'If a second concussion happens before the first has healed, symptoms can be more severe and recovery can take longer. The brain is more sensitive during this window.\n\nFor most people, proper recovery and rehab significantly reduce long-term risk. The key is giving your brain time to fully heal before returning to high-risk activity.',
    keyIdea: 'Protect the recovery window. Do not rush high-risk return.',
    videoScript:
        'If you have another concussion before fully recovering from the first, symptoms can be more intense and last longer.\n\nThat is because your brain is more sensitive during recovery.\n\nGiving your brain enough time to heal and following a gradual plan greatly reduces risk.',
    icon: Icons.warning_rounded,
    imageAsset: _imgBrain,
  ),

  'edu_headache_exercise': _EducationTopicData(
    microcopy: 'Exercise can trigger headaches because your brain is relearning how to regulate blood flow and stress. Graded exercise helps fix this.',
    explanation:
        'After a concussion, your brain has temporary changes in blood flow regulation and stress responses. Exercise increases heart rate and blood flow, which can trigger symptoms if your system is not ready yet.\n\nGraded aerobic exercise helps normalize blood flow, reduce overactive stress responses, and improve regulation over time.',
    keyIdea: 'Symptoms are feedback. Start at the right dose and progress.',
    videoScript:
        'Getting a headache with exercise after a concussion is common, and it does not mean you are causing harm.\n\nExercise can trigger symptoms if your system is not ready yet.\n\nBut exercise is also one of the best tools for recovery when done at the right level.\n\nThe goal is gradual progression, building tolerance over time.',
    icon: Icons.sports_gymnastics_rounded,
    imageAsset: _imgWalk,
  ),

  'edu_self_help': _EducationTopicData(
    microcopy: 'Gradual activity, consistency, sleep, and stress control are the most effective tools for recovery.',
    explanation:
        'Active recovery works best: gradually increase activity, track symptoms, and stay consistent.\n\nMindfulness and breathing reduce stress on the brain. Social support improves mood and outcomes.\n\nAvoid extremes. Small, steady steps lead to the best results.',
    keyIdea: 'Adjust and continue. Consistency wins.',
    videoScript:
        'The most effective way to recover is active, consistent rehab.\n\nGradually increase your activity without big spikes.\n\nFocus on movement, sleep, nutrition, and stress management.\n\nAvoid extremes. Recovery is built from small, steady steps.',
    icon: Icons.handshake_rounded,
    imageAsset: _imgWalk,
  ),

  'edu_mental_health': _EducationTopicData(
    microcopy: 'Concussions can affect mood and increase risk of anxiety or depression, but early support and activity help prevent long-term issues.',
    explanation:
        'A concussion temporarily affects brain chemistry and energy use, including areas that regulate mood and emotions. Irritability, anxiety, and feeling down are common and often improve as the brain heals.\n\nWhat helps: gradual activity, regular sleep, breathing techniques, staying connected, and talking to a provider if symptoms persist or worsen.',
    keyIdea: 'Common, not your fault, and treatable. Support helps.',
    videoScript:
        'A concussion can affect your mood because brain chemistry and communication are temporarily off.\n\nIrritability, anxiety, or feeling down is common.\n\nThe earlier you recognize changes, the sooner you can support recovery.\n\nStaying gently active, connecting with others, and using breathing tools can make a big difference.',
    icon: Icons.favorite_border_rounded,
    imageAsset: _imgBrain,
  ),

  'edu_overwhelmed': _EducationTopicData(
    microcopy: 'If you feel overwhelmed, pause, breathe, and reduce stimulation. Then restart at a lower level. Adjusting is how you progress.',
    explanation:
        'A spike often means your brain was pushed just past its current capacity. Pause, reduce stimulation, and do slow breathing. Then return at a slightly lower level.\n\nThe goal is not to stop completely, it is to adjust so you can keep progressing.',
    keyIdea: 'Adjust, do not abandon.',
    videoScript:
        'If you feel overwhelmed, it is often a sign you were pushed just past your current limit.\n\nPause and reduce stimulation. Try slow, deep breathing.\n\nThen return at a slightly lower level.\n\nThe goal is not to stop completely. It is to adjust.',
    icon: Icons.self_improvement_rounded,
    imageAsset: _imgBrain,
  ),

  'edu_emotional_changes': _EducationTopicData(
    microcopy: 'Emotional responses can change because the brain control system is temporarily less efficient. This improves as your brain heals.',
    explanation:
        'A concussion can temporarily affect communication pathways and neurotransmitters. The frontal lobe, important for regulation, can be less efficient.\n\nThink of it like physical rehab: control rebuilds gradually. Pacing, reducing stress, and breathing tools help regain balance.',
    keyIdea: 'Emotional regulation is trainable - pace and practice.',
    videoScript:
        'After a concussion, emotions can feel stronger or harder to control.\n\nThat is because regulation systems are temporarily less efficient.\n\nThis is similar to physical symptoms - it improves with time and the right approach.\n\nPacing your day and using breathing tools can help your brain regain balance.',
    icon: Icons.mood_rounded,
    imageAsset: _imgBrain,
  ),

  'edu_read_write': _EducationTopicData(
    microcopy: 'Start small, take breaks, and gradually increase tolerance. Audiobooks, larger text, and spacing can help early on.',
    explanation:
        'Reading and writing require focus, eye coordination, and mental energy. Start with short periods, take breaks, and adjust font size and brightness.\n\nUse tools like audiobooks or voice typing early on, then build up gradually.',
    keyIdea: 'Short doses + breaks rebuild tolerance.',
    videoScript:
        'Start small and build gradually.\n\nTry shorter sessions, take frequent breaks, and adjust font size or brightness.\n\nAudiobooks and voice typing can help early on.\n\nYour brain improves with the right level of challenge over time.',
    icon: Icons.menu_book_rounded,
    imageAsset: _imgWalk,
  ),

  'edu_long_term': _EducationTopicData(
    microcopy: 'Most people fully recover. Early, active rehab greatly reduces risk of lingering symptoms.',
    explanation:
        'Most people recover fully with no long-term issues. A smaller number have lingering symptoms, especially without proper management.\n\nEarly education, gradual activity, and targeted rehab reduce long-term risk. Specialists can help if symptoms persist.',
    keyIdea: 'Early active rehab lowers long-term risk.',
    videoScript:
        'Most people recover fully from a concussion.\n\nEarly education, gradual activity, and targeted rehab reduce risk of lingering symptoms.\n\nWith the right support, even prolonged symptoms can improve.',
    icon: Icons.verified_user_rounded,
    imageAsset: _imgWalk,
  ),

  'edu_return_school_work': _EducationTopicData(
    microcopy: 'Return when you can focus and complete tasks without major symptom increases. Start part-time and build up.',
    explanation:
        'You are ready when you can tolerate activity and complete tasks without symptoms worsening significantly. Most people do best returning gradually: shorter days or lighter workload, then build up.\n\nIf symptoms increase, adjust your dose and continue.',
    keyIdea: 'Gradual return beats all-or-nothing.',
    videoScript:
        'Return when you can focus and complete tasks without significant symptom spikes.\n\nStart with shorter days or lighter workloads, then build up.\n\nIf symptoms increase, that is a signal to adjust, not stop completely.',
    icon: Icons.work_rounded,
    imageAsset: _imgWalk,
  ),

  'edu_accommodations': _EducationTopicData(
    microcopy: 'Short-term supports like breaks, reduced workload, and limited screen time help you stay functional while recovering.',
    explanation:
        'Common accommodations include reduced screen time, extra breaks, extended deadlines, and quieter environments.\n\nThese supports are not a setback. They help you stay functional while your brain heals, and can be reduced as tolerance improves.',
    keyIdea: 'Use supports to keep moving forward.',
    videoScript:
        'Temporary accommodations can make a big difference.\n\nShorter days, extra breaks, reduced screen time, or extended deadlines help you stay productive while your brain heals.\n\nAs your tolerance improves, accommodations can be gradually reduced.',
    icon: Icons.tune_rounded,
    imageAsset: _imgWalk,
  ),

  'edu_contact_sports': _EducationTopicData(
    microcopy: 'Return to contact sports only after full progression, symptom-free exercise, and successful return to practice.',
    explanation:
        'You should return only after you can exercise without symptoms, rebuild coordination and endurance, and complete at least one full practice before competition.\n\nReturning too early increases risk. Taking time to fully recover improves safety.',
    keyIdea: 'Earn the return step-by-step.',
    videoScript:
        'Return to contact sports after completing a full progression.\n\nExercise symptom-free, rebuild coordination and endurance, and return to full practice before competition.\n\nJumping back too soon increases risk.',
    icon: Icons.sports_martial_arts_rounded,
    imageAsset: _imgWalk,
  ),

  'edu_prevalence': _EducationTopicData(
    microcopy: 'Concussions are very common across sports, work, and daily life - and we have strong evidence on how to treat them effectively.',
    explanation:
        'Concussions happen in sports, falls, car accidents, and everyday activities. Millions occur each year.\n\nBecause they are common, we have strong research and effective rehab strategies. You are not alone.',
    keyIdea: 'Common and treatable. There is a plan.',
    videoScript:
        'Concussions are very common.\n\nMillions occur each year across all age groups.\n\nBecause they are so common, we have strong research and effective treatments to guide recovery.\n\nYou are not alone.',
    icon: Icons.people_alt_rounded,
    imageAsset: _imgBrain,
  ),

  'edu_sleep_improve': _EducationTopicData(
    microcopy: 'Consistent schedule plus low stimulation before bed supports better recovery and energy.',
    explanation:
        'To improve sleep: keep a regular schedule, limit screens before bed, and keep your room dark and cool.\n\nGood sleep supports brain recovery and improves energy, mood, and focus.',
    keyIdea: 'Consistency is the lever for better sleep.',
    videoScript:
        'Go to bed and wake up at the same time each day.\n\nLimit screens before bed and keep your room cool and dark.\n\nBetter sleep helps restore energy, regulate mood, and improve focus.',
    icon: Icons.nightlight_round,
    imageAsset: _imgBrain,
  ),

  'edu_focus': _EducationTopicData(
    microcopy: 'Start with short, simple tasks and build up. Reduce distractions. Focus improves as your brain becomes more efficient.',
    explanation:
        'Rebuild focus like endurance: start short, reduce distractions, and gradually increase time and complexity.\n\nImproving vision, balance, and stress regulation can also free up brain energy for focus.',
    keyIdea: 'Build capacity with small steps.',
    videoScript:
        'Focus works like a muscle.\n\nStart with short tasks, reduce distractions, and build gradually.\n\nThe goal is not to push through. It is to build capacity.',
    icon: Icons.center_focus_strong_rounded,
    imageAsset: _imgWalk,
  ),

  'edu_exercise_type': _EducationTopicData(
    microcopy: 'Yes - the kind of exercise matters. Start aerobic, then progress to balance and vision, then sport/work-specific work.',
    explanation:
        'Early on, light aerobic exercise is often best. As you improve, add more complex balance, vision, and coordination tasks.\n\nThe key is gradual progression based on symptoms, not pushing too hard too fast.',
    keyIdea: 'Right dose, right type, right time.',
    videoScript:
        'Early on, light aerobic exercise helps regulate blood flow and the nervous system.\n\nAs you recover, adding balance and vision training helps retrain your brain.\n\nRecovery is progressive - the right exercise at the right time matters.',
    icon: Icons.layers_rounded,
    imageAsset: _imgWalk,
  ),

  'edu_history': _EducationTopicData(
    microcopy: 'Concussion care shifted from strict rest to active rehab because movement improves recovery.',
    explanation:
        'Older guidance emphasized strict rest. Newer research supports short rest, then early guided activity and gradual exposure.\n\nModern care focuses on functional recovery with movement and retraining.',
    keyIdea: 'Active rehab is evidence-based.',
    videoScript:
        'In the past, concussion care focused on complete rest.\n\nNewer research shows early, guided activity leads to better outcomes.\n\nToday the focus is active rehab - gradual movement, retraining the brain, and returning to function.',
    icon: Icons.history_edu_rounded,
    imageAsset: _imgBrain,
  ),

  'edu_fatigue': _EducationTopicData(
    microcopy: 'Fatigue is common: your brain is using more energy while delivering it less efficiently. It improves with gradual activity.',
    explanation:
        'After a concussion, your brain can be in an energy mismatch: higher demand with less efficient delivery.\n\nThat is why you may fatigue faster physically and mentally. This is not weakness - it is healing.\n\nGradual activity helps rebuild endurance over time.',
    keyIdea: 'Build stamina gently, like training endurance.',
    videoScript:
        'Feeling exhausted is common.\n\nYour brain uses more energy than normal but cannot deliver it as efficiently.\n\nThe goal is gradual progression, building energy back step by step.',
    icon: Icons.battery_charging_full_rounded,
    imageAsset: _imgWalk,
  ),
};
