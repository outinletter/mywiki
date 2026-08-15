"""
Personal Knowledge Wiki - 웹 인터페이스
Flask 기반 위키 질문/답변 관리 시스템
"""

import os
import re
from datetime import datetime
from flask import Flask, render_template, request, redirect, url_for, jsonify, abort
from pathlib import Path

app = Flask(__name__)

# 위키 디렉토리 경로
BASE_DIR = Path(__file__).parent
WIKI_DIR = BASE_DIR
TOPICS_DIR = WIKI_DIR / "topics"
QUESTIONS_DIR = WIKI_DIR / "questions"
DECISIONS_DIR = WIKI_DIR / "decisions"
LOG_FILE = WIKI_DIR / "log.md"
INDEX_FILE = WIKI_DIR / "index.md"


def read_markdown_file(filepath):
    """마크다운 파일을 읽어서 내용 반환"""
    try:
        with open(filepath, 'r', encoding='utf-8') as f:
            return f.read()
    except FileNotFoundError:
        return None


def parse_index():
    """index.md에서 토픽 목록 파싱"""
    content = read_markdown_file(INDEX_FILE)
    if not content:
        return []
    
    topics = []
    current_category = None
    
    for line in content.split('\n'):
        line = line.strip()
        # 카테고리 Header (##)
        if line.startswith('## '):
            current_category = line[3:]
            topics.append({'category': current_category, 'items': []})
        # 링크 항목 (- [[...]])
        elif line.startswith('- [[') and current_category:
            match = re.match(r'- \[\[([^\]]+)\]\]', line)
            if match:
                topic_name = match.group(1)
                topics[-1]['items'].append(topic_name)
    
    return topics


def get_topic_content(topic_path):
    """토픽 마크다운 파일의 내용 반환 (Frontmatter 포함)"""
    filepath = TOPICS_DIR / topic_path
    content = read_markdown_file(filepath)
    if not content:
        return None
    
    # 마크다운을 기본 HTML로 변환 (간단 변환)
    html = simple_markdown_to_html(content)
    return html


def simple_markdown_to_html(md):
    """간단한 마크다운 to HTML 변환"""
    # 제목
    md = re.sub(r'^### (.+)$', r'<h3>\1</h3>', md, flags=re.MULTILINE)
    md = re.sub(r'^## (.+)$', r'<h2>\1</h2>', md, flags=re.MULTILINE)
    md = re.sub(r'^# (.+)$', r'<h1>\1</h1>', md, flags=re.MULTILINE)
    
    # 굵은 글씨
    md = re.sub(r'\*\*(.+?)\*\*', r'<strong>\1</strong>', md)
    
    # 이탤릭
    md = re.sub(r'\*(.+?)\*', r'<em>\1</em>', md)
    
    # 목록
    md = re.sub(r'^(\d+\.) (.+)$', r'<li>\2</li>', md, flags=re.MULTILINE)
    
    # 링크 [[...]]
    md = re.sub(r'\[\[(.+?)\]\]', r'<a href="/topic/\1">\1</a>', md)
    
    # 일반 텍스트 줄바꿈
    md = re.sub(r'\n\n+', '</p><p>', md)
    md = '<p>' + md + '</p>'
    
    # HTML 태그 정리
    md = re.sub(r'</p><p>(<h[1-3]>)', r'</p>\1', md)
    md = re.sub(r'(</h[1-3]>)<p>', r'\1</p>', md)
    md = re.sub(r'<p>(<li>)', r'\1', md)
    md = re.sub(r'(</li>)<p>', r'\1', md)
    
    return md


def get_question_history():
    """질문 기록 목록 반환"""
    questions = []
    
    if not QUESTIONS_DIR.exists():
        return questions
    
    for year_dir in sorted(QUESTIONS_DIR.iterdir()):
        if year_dir.is_dir() and year_dir.name.isdigit():
            for month_dir in sorted(year_dir.iterdir()):
                if month_dir.is_dir() and month_dir.name.isdigit():
                    for q_file in sorted(month_dir.glob('*.md')):
                        content = read_markdown_file(q_file)
                        if content:
                            # 제목 추출
                            title_match = re.search(r'^# (.+)$', content, re.MULTILINE)
                            title = title_match.group(1) if title_match else q_file.stem
                            
                            # 분류 추출
                            class_match = re.search(r'Domain:\s*(.+)', content)
                            domain = class_match.group(1).strip() if class_match else ''
                            
                            questions.append({
                                'path': str(q_file.relative_to(WIKI_DIR)).replace('\\', '/'),
                                'title': title,
                                'domain': domain,
                                'date': q_file.stem[:10] if len(q_file.stem) >= 10 else q_file.stem
                            })
    
    return sorted(questions, key=lambda x: x['date'], reverse=True)


@app.route('/')
def index():
    """메인 페이지 - 위키 색인"""
    topics = parse_index()
    questions = get_question_history()[:5]  # 최근 질문 5개
    return render_template('index.html', topics=topics, recent_questions=questions)


@app.route('/topic/<path:topic_path>')
def show_topic(topic_path):
    """토픽 내용 표시"""
    # 확장자 추가
    if not topic_path.endswith('.md'):
        topic_path += '.md'
    
    content = get_topic_content(topic_path)
    if not content:
        abort(404)
    
    # 관련 토픽 추출
    related = re.findall(r'\[\[(.+?)\]\]', content)
    
    return render_template('topic.html', 
                          topic_path=topic_path.replace('.md', ''),
                          content=content,
                          related=related)


@app.route('/ask', methods=['GET', 'POST'])
def ask_question():
    """질문 입력 페이지"""
    if request.method == 'POST':
        question = request.form.get('question', '').strip()
        category = request.form.get('category', '').strip()
        
        if not question:
            return render_template('ask.html', error="질문을 입력해주세요.")
        
        # 질문 저장
        now = datetime.now()
        year = str(now.year)
        month = f"{now.month:02d}"
        date_str = now.strftime('%Y-%m-%d')
        
        # 안전한 파일명 생성
        safe_name = re.sub(r'[^\w\s-]', '', question[:50])
        safe_name = re.sub(r'\s+', '-', safe_name)
        filename = f"{date_str}-{safe_name}.md"
        
        # 디렉토리 생성
        q_dir = QUESTIONS_DIR / year / month
        q_dir.mkdir(parents=True, exist_ok=True)
        
        # 질문 파일 내용
        q_content = f"""# Original Question

{question}

## Classification

Domain: {category if category else 'General'}
Topic: 
Subtopic: 

## Answer Summary

[답변 대기 중]

## Sources

## Related Wiki

## Wiki Action

- No Wiki update
"""
        
        q_path = q_dir / filename
        with open(q_path, 'w', encoding='utf-8') as f:
            f.write(q_content)
        
        # 로그 업데이트
        log_entry = f"""
## {date_str}

### Question

{question[:100]}{'...' if len(question) > 100 else ''}

### Classification

{category if category else 'General'} → ?

### Changes

- Recorded question: questions/{year}/{month}/{filename}

### Reason

사용자 질문 기록
"""
        
        with open(LOG_FILE, 'a', encoding='utf-8') as f:
            f.write(log_entry)
        
        return redirect(url_for('question_saved', q_path=str(q_path.relative_to(WIKI_DIR)).replace('\\', '/')))
    
    return render_template('ask.html')


@app.route('/question-saved/<path:q_path>')
def question_saved(q_path):
    """질문 저장 완료 페이지"""
    return render_template('question_saved.html', q_path=q_path)


@app.route('/questions')
def list_questions():
    """질문 목록 페이지"""
    questions = get_question_history()
    return render_template('questions.html', questions=questions)


@app.route('/questions/<path:q_path>')
def view_question(q_path):
    """개별 질문 보기"""
    q_file = WIKI_DIR / q_path
    if not q_file.exists():
        abort(404)
    
    content = read_markdown_file(q_file)
    if not content:
        abort(404)
    
    return render_template('question.html', content=content, q_path=q_path)


@app.route('/api/search')
def api_search():
    """API: 위키 검색"""
    query = request.args.get('q', '').strip()
    
    if not query:
        return jsonify({'results': []})
    
    results = []
    
    # index.md에서 검색
    index_content = read_markdown_file(INDEX_FILE)
    if index_content:
        for line in index_content.split('\n'):
            if query.lower() in line.lower():
                results.append({'source': 'index.md', 'text': line.strip()})
    
    # 토픽 디렉토리에서 검색
    if TOPICS_DIR.exists():
        for topic_file in TOPICS_DIR.rglob('*.md'):
            content = read_markdown_file(topic_file)
            if content and query.lower() in content.lower():
                rel_path = str(topic_file.relative_to(WIKI_DIR)).replace('\\', '/')
                # 검색어가 포함된 줄 추출
                matching_lines = [l.strip() for l in content.split('\n') if query.lower() in l.lower()]
                results.append({
                    'source': rel_path,
                    'text': matching_lines[:3] if matching_lines else content[:200]
                })
    
    return jsonify({'query': query, 'results': results[:20]})


@app.errorhandler(404)
def not_found(e):
    return render_template('404.html'), 404


if __name__ == '__main__':
    app.run(debug=True, host='0.0.0.0', port=5000)
