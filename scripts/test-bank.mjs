import fs from 'node:fs';import assert from 'node:assert/strict';
const {questions,modules,vocabulary}=JSON.parse(fs.readFileSync('src/data/bank.json','utf8'));
assert.equal(questions.length,500);assert.equal(new Set(questions.map(q=>q.id)).size,500);assert.equal(new Set(questions.map(q=>q.text)).size,500);
for(const q of questions){assert.ok(q.options.length>=3);assert.equal(new Set(q.options).size,q.options.length);assert.ok(q.correct>=0&&q.correct<q.options.length);assert.ok(q.explanation);assert.ok(modules.some(m=>m.category===q.category));}
console.log('500 unique questions; valid options, keys, explanations; '+modules.length+' modules; '+vocabulary.length+' vocabulary cards.');
